import { Component, OnInit, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { TranslateModule } from '@ngx-translate/core';
import { ApiService, PaymentRecord, PostPaymentBody } from '../../../core/services/api.service';

@Component({
  selector: 'app-admin-payments',
  standalone: true,
  imports: [CommonModule, FormsModule, TranslateModule],
  templateUrl: './admin-payments.component.html',
  styleUrl: './admin-payments.component.scss',
})
export class AdminPaymentsComponent implements OnInit {
  private api = inject(ApiService);

  rows: PaymentRecord[] = [];
  loading = false;
  error: string | null = null;
  saving = false;
  saveError: string | null = null;
  saveOk: string | null = null;

  form: PostPaymentBody = {
    patient_id: 0,
    amount: 0,
    total_amount: 0,
    currency: 'TND',
    paid_at: '',
  };

  ngOnInit(): void {
    this.load();
  }

  load(): void {
    this.loading = true;
    this.error = null;
    this.api.getPayments().subscribe({
      next: (r) => {
        this.loading = false;
        if (r.success && r.data) {
          this.rows = r.data;
        } else {
          this.error = 'Erreur chargement';
        }
      },
      error: () => {
        this.loading = false;
        this.error = 'Erreur réseau';
      },
    });
  }

  submit(): void {
    this.saveError = null;
    this.saveOk = null;
    if (!this.form.patient_id || this.form.patient_id < 1) {
      this.saveError = 'ID patient requis';
      return;
    }
    if (this.form.amount <= 0 || this.form.total_amount < 0) {
      this.saveError = 'Montants invalides';
      return;
    }
    const body: PostPaymentBody = {
      patient_id: this.form.patient_id,
      amount: this.form.amount,
      total_amount: this.form.total_amount,
      currency: this.form.currency || 'TND',
    };
    if (this.form.paid_at) {
      body.paid_at = this.form.paid_at;
    }
    this.saving = true;
    this.api.postPayment(body).subscribe({
      next: (r) => {
        this.saving = false;
        if (r.success) {
          this.saveOk = 'Paiement enregistré';
          this.load();
        } else {
          this.saveError = r.message ?? 'Échec';
        }
      },
      error: (e) => {
        this.saving = false;
        this.saveError = e?.error?.message ?? 'Erreur';
      },
    });
  }

  formatMoney(n: number | string): string {
    const v = typeof n === 'string' ? parseFloat(n) : n;
    return new Intl.NumberFormat('fr-FR', { minimumFractionDigits: 2, maximumFractionDigits: 2 }).format(v);
  }
}
