import { Component, OnInit } from '@angular/core';
import { CommonModule } from '@angular/common';
import { RouterLink } from '@angular/router';
import { ApiService } from '../../../core/services/api.service';
import { Operation } from '../../../core/models/patient.model';

@Component({
  selector: 'app-operation-list',
  standalone: true,
  imports: [CommonModule, RouterLink],
  templateUrl: './operation-list.component.html',
  styleUrl: './operation-list.component.scss',
})
export class OperationListComponent implements OnInit {
  operations: Operation[] = [];
  loading = true;
  error = '';

  constructor(private api: ApiService) {}

  ngOnInit(): void {
    this.api.getOperations().subscribe({
      next: (r) => {
        this.operations = r.data ?? [];
        this.loading = false;
      },
      error: (err) => {
        this.error = err.error?.message ?? 'Erreur';
        this.loading = false;
      },
    });
  }
}
