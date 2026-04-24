import { ChangeDetectorRef, Component, ElementRef, ViewChild, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { Router, ActivatedRoute } from '@angular/router';
import { loadStripe } from '@stripe/stripe-js';
import type { Stripe, StripeElements, StripePaymentElement } from '@stripe/stripe-js';
import { AuthService } from '../../../core/services/auth.service';
import { ApiService, LabAppointment, PaymentBalancePayload } from '../../../core/services/api.service';
import { apiConfig } from '../../../core/config/api.config';
import { ChatbotWidgetComponent } from '../../chatbot/chatbot-widget.component';
import { NotificationItem } from '../../../core/models/notification.model';

@Component({
  selector: 'app-patient-use-mobile',
  standalone: true,
  imports: [CommonModule, FormsModule, ChatbotWidgetComponent],
  templateUrl: './patient-use-mobile.component.html',
  styles: [
    `
      .patient-mobile-page {
        background: linear-gradient(135deg, #f0f9ff 0%, #f8fafc 50%, #fdf4ff 100%);
      }
      .patient-mobile-card {
        max-width: 440px;
        border-radius: 24px;
        border: 1px solid rgba(99, 102, 241, 0.15);
        box-shadow: 0 25px 50px -12px rgba(99, 102, 241, 0.15);
        backdrop-filter: blur(20px);
      }
      .patient-mobile-icon {
        width: 80px;
        height: 80px;
        margin: 0 auto;
        border-radius: 20px;
        background: linear-gradient(135deg, #6366f1, #8b5cf6);
        color: #fff;
        display: flex;
        align-items: center;
        justify-content: center;
        font-size: 2.5rem;
        box-shadow: 0 10px 30px rgba(99, 102, 241, 0.35);
      }
      .qr-box {
        border-radius: 14px;
        min-height: 184px;
        min-width: 184px;
      }
    `,
  ],
})
export class PatientUseMobileComponent {
  private auth = inject(AuthService);
  private api = inject(ApiService);
  private router = inject(Router);
  private route = inject(ActivatedRoute);
  private cdr = inject(ChangeDetectorRef);

  @ViewChild('stripeMount') stripeMount?: ElementRef<HTMLDivElement>;

  qrDataUrl: string | null = null;
  publicUrl: string | null = null;

  balance: PaymentBalancePayload | null = null;
  balanceLoading = false;
  stripeError: string | null = null;
  stripeSuccessMsg: string | null = null;
  stripeBusy = false;
  stripeSubmitting = false;
  paypalLoading = false;

  showStripeForm = false;
  stripeMountReady = false;
  private stripeInstance: Stripe | null = null;
  private elements: StripeElements | null = null;
  private paymentElement: StripePaymentElement | null = null;
  private stripeReturnHandled = false;

  labAppointments: LabAppointment[] = [];
  labLoading = false;
  labSaving = false;
  labScheduled = '';
  labNote = '';

  notifications: NotificationItem[] = [];
  notificationsLoading = false;

  constructor() {
    void this.loadQr();
    void this.loadBalance();
    void this.loadLab();
    void this.loadNotifications();
    this.route.queryParamMap.subscribe((q) => {
      if (this.stripeReturnHandled) return;
      const pi = q.get('payment_intent');
      const redirectStatus = q.get('redirect_status');
      if (pi && redirectStatus === 'succeeded') {
        this.stripeReturnHandled = true;
        void this.finalizeStripeReturn(pi);
      } else if (pi && redirectStatus === 'failed') {
        this.stripeReturnHandled = true;
        this.stripeError = 'Le paiement par carte a échoué ou a été annulé.';
      }
    });
  }

  formatMoney(n: number): string {
    return new Intl.NumberFormat('fr-FR', { minimumFractionDigits: 2, maximumFractionDigits: 2 }).format(n);
  }

  private loadLab(): void {
    this.labLoading = true;
    this.api.getLabAppointments().subscribe({
      next: (r) => {
        this.labLoading = false;
        if (r.success && r.data) {
          this.labAppointments = r.data;
        }
      },
      error: () => {
        this.labLoading = false;
      },
    });
  }

  private loadNotifications(): void {
    this.notificationsLoading = true;
    this.api.getNotifications({ limit: 50 }).subscribe({
      next: (r) => {
        this.notificationsLoading = false;
        this.notifications = r.data ?? [];
      },
      error: () => {
        this.notificationsLoading = false;
      },
    });
  }

  submitLabAppointment(): void {
    if (!this.labScheduled) return;
    this.labSaving = true;
    const iso = new Date(this.labScheduled).toISOString();
    this.api.postLabAppointment({ scheduled_at: iso, patient_note: this.labNote || undefined }).subscribe({
      next: () => {
        this.labSaving = false;
        this.labNote = '';
        void this.loadLab();
      },
      error: () => {
        this.labSaving = false;
      },
    });
  }

  cancelLabAppointment(a: LabAppointment): void {
    if (a.status !== 'pending') return;
    this.api.cancelLabAppointment(a.id).subscribe({ next: () => void this.loadLab() });
  }

  private loadBalance(): void {
    this.balanceLoading = true;
    this.api.getPaymentBalance().subscribe({
      next: (r) => {
        this.balanceLoading = false;
        if (r.success && r.data) {
          this.balance = r.data;
        }
      },
      error: () => {
        this.balanceLoading = false;
      },
    });
  }

  private async loadQr(): Promise<void> {
    this.qrDataUrl = null;
    this.publicUrl = null;
    this.api.getMyPatient().subscribe({
      next: async (r) => {
        const token = r.data?.qr_public_token ?? null;
        if (!token) return;
        this.publicUrl = `${apiConfig.publicAppOrigin}/public/dossier/${encodeURIComponent(token)}`;
        try {
          const QRCode = (await import('qrcode')).default;
          this.qrDataUrl = await QRCode.toDataURL(this.publicUrl, { width: 200, margin: 1 });
        } catch {
          this.qrDataUrl = null;
        }
      },
      error: () => {},
    });
  }

  startStripePayment(): void {
    this.stripeError = null;
    this.stripeSuccessMsg = null;
    this.resetStripeUi();
    this.stripeBusy = true;
    this.api.postOnlinePaymentIntent({ provider: 'stripe' }).subscribe({
      next: async (res) => {
        this.stripeBusy = false;
        if (!res.success || !res.data?.client_secret || !res.data.publishable_key) {
          this.stripeError = res.message ?? 'Paiement par carte indisponible (vérifiez la configuration Stripe côté serveur).';
          return;
        }
        const stripe = await loadStripe(res.data.publishable_key);
        if (!stripe) {
          this.stripeError = 'Impossible de charger Stripe.';
          return;
        }
        this.stripeInstance = stripe;
        this.elements = stripe.elements({ clientSecret: res.data.client_secret });
        this.showStripeForm = true;
        this.stripeMountReady = true;
        this.cdr.detectChanges();
        setTimeout(() => {
          const el = this.stripeMount?.nativeElement;
          if (!el || !this.elements) return;
          try {
            this.paymentElement?.unmount();
          } catch {
            /* */
          }
          this.paymentElement = this.elements.create('payment');
          this.paymentElement.mount(el);
        }, 0);
      },
      error: () => {
        this.stripeBusy = false;
        this.stripeError = 'Erreur réseau.';
      },
    });
  }

  async submitStripePayment(): Promise<void> {
    if (!this.stripeInstance || !this.elements) return;
    this.stripeSubmitting = true;
    this.stripeError = null;
    const returnUrl = `${window.location.origin}/patient-use-mobile`;
    const { error } = await this.stripeInstance.confirmPayment({
      elements: this.elements,
      confirmParams: { return_url: returnUrl },
    });
    this.stripeSubmitting = false;
    if (error) {
      this.stripeError = error.message ?? 'Paiement refusé.';
    }
  }

  private finalizeStripeReturn(paymentIntentId: string): void {
    this.api.confirmStripePayment(paymentIntentId).subscribe({
      next: (r) => {
        if (r.success) {
          this.stripeSuccessMsg = r.data?.duplicate ? 'Paiement déjà enregistré.' : 'Paiement enregistré. Merci.';
          void this.loadBalance();
          this.resetStripeUi();
          void this.router.navigate(['/patient-use-mobile'], { replaceUrl: true });
        } else {
          this.stripeError = r.message ?? 'Confirmation impossible.';
        }
      },
      error: () => {
        this.stripeError = 'Impossible de confirmer le paiement auprès du serveur.';
      },
    });
  }

  private resetStripeUi(): void {
    this.showStripeForm = false;
    this.stripeMountReady = false;
    try {
      this.paymentElement?.unmount();
    } catch {
      /* */
    }
    this.paymentElement = null;
    this.elements = null;
    this.stripeInstance = null;
  }

  startPayPal(): void {
    this.stripeError = null;
    this.paypalLoading = true;
    this.api.postOnlinePaymentIntent({ provider: 'paypal' }).subscribe({
      next: (res) => {
        this.paypalLoading = false;
        if (res.success && res.data?.approval_url) {
          window.location.href = res.data.approval_url;
          return;
        }
        this.stripeError = res.message ?? 'PayPal indisponible (clés ou montant).';
      },
      error: () => {
        this.paypalLoading = false;
        this.stripeError = 'Erreur réseau.';
      },
    });
  }

  logout(): void {
    this.auth.logout().subscribe(() => this.router.navigate(['/login']));
  }
}
