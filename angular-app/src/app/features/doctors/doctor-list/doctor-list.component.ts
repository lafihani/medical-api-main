import { Component, OnInit, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import { ApiService } from '../../../core/services/api.service';
import { User } from '../../../core/models/user.model';

@Component({
  selector: 'app-doctor-list',
  standalone: true,
  imports: [CommonModule],
  templateUrl: './doctor-list.component.html',
  styleUrl: './doctor-list.component.scss',
})
export class DoctorListComponent implements OnInit {
  private api = inject(ApiService);

  doctors: User[] = [];
  loading = true;
  error = '';

  ngOnInit(): void {
    this.api.getDoctors().subscribe({
      next: (r) => {
        this.doctors = r.data ?? [];
        this.loading = false;
      },
      error: (err) => {
        this.error = err.error?.message ?? 'Erreur';
        this.loading = false;
      },
    });
  }
}
