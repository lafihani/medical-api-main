import { Component, OnInit, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import { RouterLink } from '@angular/router';
import { ApiService } from '../../../core/services/api.service';
import { PortalService } from '../../../core/services/portal.service';
import type { LabDocument } from '../../../core/models/patient.model';
import { PatientQrWidgetComponent } from '../../patients/patient-qr-widget/patient-qr-widget.component';

@Component({
  selector: 'app-lab-dashboard',
  standalone: true,
  imports: [CommonModule, RouterLink, PatientQrWidgetComponent],
  templateUrl: './lab-dashboard.component.html',
  styleUrl: './lab-dashboard.component.scss',
})
export class LabDashboardComponent implements OnInit {
  private api = inject(ApiService);
  portal = inject(PortalService);

  patientsCount = 0;
  documentsCount = 0;
  recent: LabDocument[] = [];
  loading = true;
  error = '';

  ngOnInit(): void {
    this.loading = true;
    this.api.getPatients().subscribe({
      next: (pr) => {
        this.patientsCount = pr.data?.length ?? 0;
        this.api.getLabDocuments().subscribe({
          next: (dr) => {
            const list = dr.data ?? [];
            this.documentsCount = list.length;
            this.recent = list.slice(0, 8);
            this.loading = false;
          },
          error: (e) => {
            this.error = e.error?.message ?? 'Erreur chargement documents';
            this.loading = false;
          },
        });
      },
      error: (e) => {
        this.error = e.error?.message ?? 'Erreur';
        this.loading = false;
      },
    });
  }
}
