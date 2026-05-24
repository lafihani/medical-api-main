import { Component, OnInit, OnDestroy, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import { RouterLink } from '@angular/router';
import { TranslateModule } from '@ngx-translate/core';
import { ApiService, DashboardRecentPayment } from '../../core/services/api.service';
import { AuthService } from '../../core/services/auth.service';
import { AppTranslateService } from '../../core/services/translate.service';
import { PortalService } from '../../core/services/portal.service';
import { Operation, Patient } from '../../core/models/patient.model';
import { NotificationItem } from '../../core/models/notification.model';
import { PatientQrWidgetComponent } from '../patients/patient-qr-widget/patient-qr-widget.component';
import { NotificationRealtimeService } from '../../core/services/notification-realtime.service';
import { dashImageUrls, dashImageFallbacks, dashNurseStripUrl, type DashImageKey } from './dashboard-image-assets';

@Component({
  selector: 'app-dashboard',
  standalone: true,
  imports: [CommonModule, RouterLink, TranslateModule, PatientQrWidgetComponent],
  templateUrl: './dashboard.component.html',
  styleUrl: './dashboard.component.scss',
})
export class DashboardComponent implements OnInit, OnDestroy {
  /** Photos `src/assets/images/` — voir `dashboard-image-assets.ts` pour les noms de fichiers. */
  readonly dashImages = dashImageUrls;
  /** Bandeau mobile infirmier (image7). */
  readonly dashNurseStrip = dashNurseStripUrl;

  private api = inject(ApiService);
  auth = inject(AuthService);
  translate = inject(AppTranslateService);
  portal = inject(PortalService);
  private realtime = inject(NotificationRealtimeService);

  availability: 'available' | 'busy' | 'offline' | 'on_call' = 'available';
  availabilityLoading = false;

  stats = {
    patients: 0,
    doctors: 0,
    appointments: 0,
    alerts: 0,
    secretaries: 0,
    paymentsToday: 0,
    paymentsMonth: 0,
  };
  recentPayments: DashboardRecentPayment[] = [];
  chartLabels: string[] = [];
  chartValues: number[] = [];
  recentAppointments: Operation[] = [];
  loading = true;
  chartLoading = true;

  /** Médecin : notifications non lues (rafraîchissement pour voir les messages admin). */
  doctorInbox: NotificationItem[] = [];
  private doctorPollId: ReturnType<typeof setInterval> | null = null;

  /** Infirmier : notifications admin (orientation patient), rafraîchissement périodique. */
  nurseInbox: NotificationItem[] = [];
  private nursePollId: ReturnType<typeof setInterval> | null = null;

  /** Infirmier : aperçu des patients avec chambre (pas d’API stats). */
  nursePatientPreview: Patient[] = [];

  private static readonly ADMIN_ORIENT_TYPES = new Set(['admin.patient_orient_staff', 'admin.patient_situation_update']);

  ngOnInit(): void {
    if (this.auth.isNurse()) {
      this.loading = false;
      this.chartLoading = false;
      this.recentAppointments = [];
      this.loadNursePatientPreview();
      this.loadNurseInbox();
      // Temps réel: mise à jour inbox (fallback polling conservé)
      this.realtime.start();
      this.realtime.notifications$.subscribe((n) => {
        if (this.isAdminOrientNotification(n) || !n.read_at) {
          this.nurseInbox = [n, ...this.nurseInbox.filter((x) => x.id !== n.id)].slice(0, 12);
        }
      });
      this.nursePollId = setInterval(() => {
        this.loadNurseInbox();
        this.loadNursePatientPreview();
      }, 10000);
      return;
    }

    // Dashboards "stats" seulement pour Admin & Médecin (API /dashboard/* est protégé).
    if (!this.auth.isAdmin() && !this.auth.isDoctor()) {
      this.loading = false;
      this.chartLoading = false;
      this.recentAppointments = [];
      return;
    }
    this.loadStats();
    this.loadChart();
    this.loadRecentAppointments();
    this.loadAvailability();
    if (this.auth.isDoctor()) {
      this.loadDoctorInbox();
      this.realtime.start();
      this.realtime.notifications$.subscribe((n) => {
        if (this.isAdminOrientNotification(n) || !n.read_at) {
          this.doctorInbox = [n, ...this.doctorInbox.filter((x) => x.id !== n.id)].slice(0, 12);
        }
      });
      this.doctorPollId = setInterval(() => this.loadDoctorInbox(), 10000);
    }
  }

  ngOnDestroy(): void {
    if (this.doctorPollId != null) {
      clearInterval(this.doctorPollId);
      this.doctorPollId = null;
    }
    if (this.nursePollId != null) {
      clearInterval(this.nursePollId);
      this.nursePollId = null;
    }
  }

  isAdminOrientNotification(n: NotificationItem): boolean {
    return DashboardComponent.ADMIN_ORIENT_TYPES.has(n.type);
  }

  loadNursePatientPreview(): void {
    this.api.getPatients().subscribe({
      next: (r) => {
        const list = r.data ?? [];
        this.nursePatientPreview = list.slice(0, 24);
      },
      error: () => (this.nursePatientPreview = []),
    });
  }

  nursePatientName(p: Patient): string {
    const fn = p.first_name;
    const ln = p.last_name;
    if (fn || ln) return [fn, ln].filter(Boolean).join(' ');
    return p.user?.name ?? `#${p.id}`;
  }

  loadDoctorInbox(): void {
    this.api.getNotifications({ unread: true, limit: 20 }).subscribe({
      next: (r) => {
        if (r.success && r.data) {
          const adminPatient = r.data.filter((n) => this.isAdminOrientNotification(n));
          const rest = r.data.filter((n) => !this.isAdminOrientNotification(n));
          this.doctorInbox = [...adminPatient, ...rest].slice(0, 12);
        }
      },
      error: () => {},
    });
  }

  loadNurseInbox(): void {
    this.api.getNotifications({ unread: true, limit: 20 }).subscribe({
      next: (r) => {
        if (r.success && r.data) {
          const adminPatient = r.data.filter((n) => this.isAdminOrientNotification(n));
          const rest = r.data.filter((n) => !this.isAdminOrientNotification(n));
          this.nurseInbox = [...adminPatient, ...rest].slice(0, 12);
        }
      },
      error: () => {},
    });
  }

  loadAvailability(): void {
    if (!this.auth.isDoctor()) return;
    this.api.doctorAvailabilityGet().subscribe({
      next: (r) => {
        const s = (r.data as unknown as { status?: string })?.status;
        if (s === 'available' || s === 'busy' || s === 'offline' || s === 'on_call') {
          this.availability = s;
        }
      },
      error: () => {},
    });
  }

  setAvailability(s: 'available' | 'busy' | 'offline' | 'on_call'): void {
    if (!this.auth.isDoctor() || this.availabilityLoading) return;
    this.availabilityLoading = true;
    this.api.doctorAvailabilitySet(s).subscribe({
      next: () => {
        this.availability = s;
        this.availabilityLoading = false;
      },
      error: () => (this.availabilityLoading = false),
    });
  }

  loadStats(): void {
    this.loading = true;
    this.api.getDashboardStats().subscribe({
      next: (r) => {
        if (r.success && r.data) {
          this.stats = {
            patients: r.data.patients ?? 0,
            doctors: r.data.doctors ?? 0,
            appointments: r.data.appointments ?? 0,
            alerts: r.data.alerts ?? 0,
            secretaries: (r.data as any).secretaries ?? 0,
            paymentsToday: r.data.payments_today ?? 0,
            paymentsMonth: r.data.payments_month ?? 0,
          };
          this.recentPayments = r.data.recent_payments ?? [];
        }
        this.loading = false;
      },
      error: () => (this.loading = false),
    });
  }

  loadChart(): void {
    this.chartLoading = true;
    this.api.getDashboardChartData(30).subscribe({
      next: (r) => {
        if (r.success && r.data) {
          this.chartLabels = r.data.labels ?? [];
          this.chartValues = r.data.consultations ?? [];
        }
        this.chartLoading = false;
      },
      error: () => (this.chartLoading = false),
    });
  }

  loadRecentAppointments(): void {
    this.api.getRecentAppointments(10).subscribe({
      next: (r) => {
        this.recentAppointments = (r.data ?? []).slice(0, 10);
      },
      error: () => {},
    });
  }

  getChartMax(): number {
    const m = Math.max(...this.chartValues, 1);
    return m;
  }

  deleteOperation(id: number): void {
    if (!confirm(this.translate.instant('DASHBOARD.DELETE_APPOINTMENT'))) return;
    this.api.deleteOperation(id).subscribe({
      next: () => this.loadRecentAppointments(),
      error: () => {},
    });
  }

  chamberLabel(p: Patient | undefined | null): string {
    const c = p?.chamber_number?.trim();
    return c ? c : '—';
  }

  patientName(op: Operation): string {
    const p = op.patient;
    const prefix = this.translate.instant('COMMON.PATIENT_PREFIX');
    if (!p) return `${prefix}${op.patient_id}`;
    const fn = (p as unknown as { first_name?: string }).first_name;
    const ln = (p as unknown as { last_name?: string }).last_name;
    if (fn || ln) return [fn, ln].filter(Boolean).join(' ');
    return (p as unknown as { user?: { name?: string } }).user?.name ?? `${prefix}${op.patient_id}`;
  }

  doctorName(op: Operation): string {
    const d = op.doctor;
    const prefix = this.translate.instant('COMMON.DOCTOR_PREFIX');
    return (d as unknown as { name?: string })?.name ?? `${prefix}${op.doctor_id}`;
  }

  formatMoney(n: number | string | undefined): string {
    const v = typeof n === 'string' ? parseFloat(n) : Number(n ?? 0);
    return new Intl.NumberFormat('fr-FR', { minimumFractionDigits: 2, maximumFractionDigits: 2 }).format(v);
  }

  paymentPatientName(p: DashboardRecentPayment): string {
    return p.patient?.user?.name ?? (p.patient_id != null ? `#${p.patient_id}` : '—');
  }

  /** JPG/PNG → variante .webp si présente, sinon SVG de secours (évite image cassée). */
  onNurseStripError(ev: Event): void {
    const wrap = (ev.target as HTMLElement | null)?.closest('.dash-nurse-banner');
    if (wrap) (wrap as HTMLElement).style.display = 'none';
  }

  onDashImageError(ev: Event, key: DashImageKey): void {
    const el = ev.target as HTMLImageElement;
    if (el.dataset['dashImgDone'] === '1') return;
    const step = Number(el.dataset['dashImgStep'] ?? 0);
    const primary = dashImageUrls[key];
    if (step === 0) {
      const alt = primary.replace(/\.(jpe?g|png)$/i, '.webp');
      if (alt !== primary) {
        el.dataset['dashImgStep'] = '1';
        el.src = alt;
        return;
      }
    }
    el.dataset['dashImgDone'] = '1';
    el.src = dashImageFallbacks[key];
  }
}
