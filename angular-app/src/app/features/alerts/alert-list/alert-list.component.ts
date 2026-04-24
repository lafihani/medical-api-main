import { Component, OnInit, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import { RouterLink } from '@angular/router';
import { ApiService } from '../../../core/services/api.service';
import { PortalService } from '../../../core/services/portal.service';
import { Alert } from '../../../core/models/patient.model';

@Component({
  selector: 'app-alert-list',
  standalone: true,
  imports: [CommonModule, RouterLink],
  templateUrl: './alert-list.component.html',
  styleUrl: './alert-list.component.scss',
})
export class AlertListComponent implements OnInit {
  private api = inject(ApiService);
  readonly portal = inject(PortalService);

  alerts: Alert[] = [];
  loading = true;
  error = '';

  ngOnInit(): void {
    this.load();
  }

  load(): void {
    this.loading = true;
    this.api.getAlerts().subscribe({
      next: (r) => {
        this.alerts = r.data ?? [];
        this.loading = false;
      },
      error: (err) => {
        this.error = err.error?.message ?? 'Erreur';
        this.loading = false;
      },
    });
  }

  acknowledge(id: number): void {
    this.api.acknowledgeAlert(id).subscribe({
      next: () => this.load(),
      error: (err) => (this.error = err.error?.message ?? 'Erreur'),
    });
  }
}
