import { Component, OnInit, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import { ApiService } from '../../../core/services/api.service';
import { PortalService } from '../../../core/services/portal.service';
import { NotificationItem } from '../../../core/models/notification.model';
import { AuthService } from '../../../core/services/auth.service';

@Component({
  selector: 'app-notification-list',
  standalone: true,
  imports: [CommonModule],
  templateUrl: './notification-list.component.html',
  styleUrl: './notification-list.component.scss',
})
export class NotificationListComponent implements OnInit {
  private api = inject(ApiService);
  private auth = inject(AuthService);
  readonly portal = inject(PortalService);

  items: NotificationItem[] = [];
  loading = true;
  error = '';

  ngOnInit(): void {
    this.load();
  }

  load(): void {
    this.loading = true;
    this.error = '';
    const role = this.auth.user()?.role;
    const audience =
      role === 'Admin'
        ? 'admin'
        : role === 'Doctor'
          ? 'doctor'
          : role === 'Nurse'
            ? 'nurse'
            : role === 'Laboratory'
              ? 'laboratory'
              : role === 'Accountant'
                ? 'accountant'
                : undefined;

    this.api.getNotifications({ limit: 100, audience }).subscribe({
      next: (r) => {
        this.items = r.data ?? [];
        this.loading = false;
      },
      error: (err) => {
        this.error = err.error?.message ?? 'Erreur';
        this.loading = false;
      },
    });
  }

  markRead(n: NotificationItem): void {
    if (n.read_at) return;
    this.api.markNotificationRead(n.id).subscribe({ next: () => this.load() });
  }

  acknowledge(n: NotificationItem): void {
    this.api.acknowledgeNotification(n.id).subscribe({ next: () => this.load() });
  }
}

