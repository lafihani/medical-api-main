import { Component, OnInit } from '@angular/core';
import { CommonModule } from '@angular/common';
import { RouterLink } from '@angular/router';
import { ApiService } from '../../../core/services/api.service';
import { HealthIndicator } from '../../../core/models/patient.model';

@Component({
  selector: 'app-health-indicator-list',
  standalone: true,
  imports: [CommonModule, RouterLink],
  templateUrl: './health-indicator-list.component.html',
  styleUrl: './health-indicator-list.component.scss',
})
export class HealthIndicatorListComponent implements OnInit {
  indicators: HealthIndicator[] = [];
  loading = true;
  error = '';

  constructor(private api: ApiService) {}

  ngOnInit(): void {
    this.api.getHealthIndicators().subscribe({
      next: (r) => {
        this.indicators = r.data ?? [];
        this.loading = false;
      },
      error: (err) => {
        this.error = err.error?.message ?? 'Erreur';
        this.loading = false;
      },
    });
  }
}
