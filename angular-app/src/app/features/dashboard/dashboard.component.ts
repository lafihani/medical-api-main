import { Component, OnInit, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import { RouterLink } from '@angular/router';
import { TranslateModule } from '@ngx-translate/core';
import { ApiService } from '../../core/services/api.service';
import { AuthService } from '../../core/services/auth.service';
import { AppTranslateService } from '../../core/services/translate.service';
import { PortalService } from '../../core/services/portal.service';
import { Operation } from '../../core/models/patient.model';
import { PatientQrWidgetComponent } from '../patients/patient-qr-widget/patient-qr-widget.component';

@Component({
  selector: 'app-dashboard',
  standalone: true,
  imports: [CommonModule, RouterLink, TranslateModule, PatientQrWidgetComponent],
  templateUrl: './dashboard.component.html',
  styleUrl: './dashboard.component.scss',
})
export class DashboardComponent implements OnInit {
  private api = inject(ApiService);
  auth = inject(AuthService);
  translate = inject(AppTranslateService);
  portal = inject(PortalService);

  availability: 'available' | 'busy' | 'offline' | 'on_call' = 'available';
  availabilityLoading = false;

  stats = {
    patients: 0,
    doctors: 0,
    appointments: 0,
    alerts: 0,
  };
  chartLabels: string[] = [];
  chartValues: number[] = [];
  recentAppointments: Operation[] = [];
  loading = true;
  chartLoading = true;

  ngOnInit(): void {
    this.loadStats();
    this.loadChart();
    this.loadRecentAppointments();
    this.loadAvailability();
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
          this.stats = { ...r.data };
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
}
