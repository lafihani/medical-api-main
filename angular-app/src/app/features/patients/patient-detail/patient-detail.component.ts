import { Component, OnInit, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { ActivatedRoute, RouterLink } from '@angular/router';
import { ApiService } from '../../../core/services/api.service';
import { AuthService } from '../../../core/services/auth.service';
import { PortalService } from '../../../core/services/portal.service';
import { Patient } from '../../../core/models/patient.model';
import { apiConfig } from '../../../core/config/api.config';

@Component({
  selector: 'app-patient-detail',
  standalone: true,
  imports: [CommonModule, RouterLink, FormsModule],
  templateUrl: './patient-detail.component.html',
  styleUrl: './patient-detail.component.scss',
})
export class PatientDetailComponent implements OnInit {
  patient: Patient | null = null;
  loading = true;
  error = '';
  apiConfig = apiConfig;

  portal = inject(PortalService);

  admissionAtEdit = '';
  dischargeAtEdit = '';
  billingNotesEdit = '';
  billingTotalDueEdit: number | null = null;
  billingLinesEdit: { label: string; amount: number }[] = [{ label: '', amount: 0 }];
  savingBilling = false;

  constructor(
    private route: ActivatedRoute,
    private api: ApiService,
    public auth: AuthService
  ) {}

  ngOnInit(): void {
    const id = this.route.snapshot.paramMap.get('id');
    if (id) {
      this.api.getPatient(+id).subscribe({
        next: (r) => {
          this.patient = r.data;
          this.syncBillingEdits();
          this.loading = false;
        },
        error: (err) => {
          this.error = err.error?.message ?? 'Patient non trouvé';
          this.loading = false;
        },
      });
    } else {
      this.loading = false;
    }
  }

  /** Modifier les coordonnées (admin uniquement). */
  canEditCoords(): boolean {
    return this.auth.isAdmin();
  }

  showSuivi(): boolean {
    return this.auth.isAdmin() || this.auth.isDoctor();
  }

  showMessage(): boolean {
    return this.auth.isAdmin() || this.auth.isDoctor();
  }

  isLab(): boolean {
    return this.auth.isLaboratory();
  }

  isAccountant(): boolean {
    return this.auth.isAccountant();
  }

  private syncBillingEdits(): void {
    const p = this.patient;
    if (!p) return;
    this.admissionAtEdit = p.admission_at ? p.admission_at.slice(0, 16) : '';
    this.dischargeAtEdit = p.discharge_at ? p.discharge_at.slice(0, 16) : '';
    this.billingNotesEdit = p.billing_notes ?? '';
    this.billingTotalDueEdit = p.billing_total_due != null ? Number(p.billing_total_due) : null;
    const lines = p.billing_breakdown?.length
      ? p.billing_breakdown.map((l) => ({ label: l.label, amount: Number(l.amount) }))
      : [{ label: '', amount: 0 }];
    this.billingLinesEdit = lines.length ? lines : [{ label: '', amount: 0 }];
  }

  addBillingLine(): void {
    this.billingLinesEdit.push({ label: '', amount: 0 });
  }

  removeBillingLine(index: number): void {
    this.billingLinesEdit.splice(index, 1);
    if (!this.billingLinesEdit.length) {
      this.billingLinesEdit = [{ label: '', amount: 0 }];
    }
  }

  /** Présence (entrée / sortie) et facturation — réservé à l’admin, aligné sur le paiement patient. */
  savePresenceBilling(): void {
    if (!this.patient || !this.auth.isAdmin()) return;
    const breakdown = this.billingLinesEdit
      .filter((l) => l.label.trim() !== '')
      .map((l) => ({ label: l.label.trim(), amount: Number(l.amount) || 0 }));
    this.savingBilling = true;
    const body: Record<string, unknown> = {
      admission_at: this.admissionAtEdit || null,
      discharge_at: this.dischargeAtEdit || null,
      billing_notes: this.billingNotesEdit || null,
      billing_total_due: this.billingTotalDueEdit,
    };
    if (breakdown.length) {
      body['billing_breakdown'] = breakdown;
    } else {
      body['billing_breakdown'] = [];
    }
    this.api
      .updatePatient(this.patient.id, body as Partial<Patient>)
      .subscribe({
        next: (r) => {
          this.savingBilling = false;
          this.patient = r.data;
          this.syncBillingEdits();
        },
        error: () => (this.savingBilling = false),
      });
  }

  getHealthIndicators() {
    return this.patient?.health_indicators ?? this.patient?.healthIndicators ?? [];
  }
}
