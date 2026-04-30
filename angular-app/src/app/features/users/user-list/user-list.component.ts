import { Component, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import { RouterLink } from '@angular/router';
import { FormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { ApiService } from '../../../core/services/api.service';
import { AuthService } from '../../../core/services/auth.service';

@Component({
  selector: 'app-user-list',
  standalone: true,
  imports: [CommonModule, RouterLink, ReactiveFormsModule],
  templateUrl: './user-list.component.html',
  styleUrl: './user-list.component.scss',
})
export class UserListComponent {
  auth = inject(AuthService);
  private api = inject(ApiService);
  private fb = inject(FormBuilder);

  form = this.fb.nonNullable.group({
    name: ['', [Validators.required, Validators.minLength(2)]],
    username: ['', Validators.required],
    email: ['', [Validators.required, Validators.email]],
    password: [''],
    role: ['Patient' as string, Validators.required],
    send_credentials: [false],
    phone: [''],
  });

  roles = [
    { value: 'Admin', label: 'Administrateur' },
    { value: 'Doctor', label: 'Médecin' },
    { value: 'Nurse', label: 'Infirmier(ère)' },
    { value: 'Secretary', label: 'Réception' },
    { value: 'Patient', label: 'Patient' },
    { value: 'Laboratory', label: 'Laboratoire' },
    { value: 'Accountant', label: 'Comptable' },
  ];

  loading = false;
  message = '';
  error = '';
  generatedPassword: string | null = null;

  submit(): void {
    if (!this.auth.isAdmin()) {
      this.error = 'Accès refusé. Seul l’administrateur peut créer des comptes.';
      return;
    }
    if (this.form.invalid || this.loading) return;
    this.message = '';
    this.error = '';
    this.generatedPassword = null;
    this.loading = true;
    const v = this.form.getRawValue();
    const body: {
      name: string;
      username: string;
      email: string;
      password?: string;
      role: string;
      send_credentials?: boolean;
      phone?: string;
    } = {
      name: v.name,
      username: v.username,
      email: v.email,
      role: v.role,
      send_credentials: v.send_credentials,
      phone: v.phone || undefined,
    };
    if (v.password?.trim()) {
      body.password = v.password.trim();
    }
    this.api.adminCreateUser(body).subscribe({
      next: (r) => {
        this.loading = false;
        if (r.success) {
          this.message = r.message ?? 'Utilisateur créé.';
          this.generatedPassword = r.generated_password ?? null;
          this.form.reset({
            name: '',
            username: '',
            email: '',
            password: '',
            role: 'Patient',
            send_credentials: false,
            phone: '',
          });
        } else {
          this.error = r.message ?? 'Erreur';
        }
      },
      error: (err) => {
        this.loading = false;
        const e = err?.error;
        this.error = e?.message ?? 'Erreur réseau';
        if (e?.errors) {
          const first = Object.values(e.errors)[0];
          if (Array.isArray(first)) this.error = (first as string[])[0];
        }
      },
    });
  }
}
