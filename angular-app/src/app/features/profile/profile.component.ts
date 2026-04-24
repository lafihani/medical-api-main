import { Component, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import { AuthService } from '../../core/services/auth.service';
import { ApiService } from '../../core/services/api.service';

@Component({
  selector: 'app-profile',
  standalone: true,
  imports: [CommonModule],
  templateUrl: './profile.component.html',
  styleUrl: './profile.component.scss',
})
export class ProfileComponent {
  auth = inject(AuthService);
  api = inject(ApiService);
  user = this.auth.user;
  profileError = '';
  profileLoading = false;

  onProfilePhotoChange(event: Event): void {
    const input = event.target as HTMLInputElement;
    const file = input.files?.[0];
    if (!file) return;
    if (!file.type.startsWith('image/')) {
      this.profileError = 'Veuillez choisir une image.';
      return;
    }
    this.profileError = '';
    this.profileLoading = true;
    this.api.uploadProfilePhoto(file).subscribe({
      next: (r) => {
        if (r.user) {
          this.auth.refreshUser().subscribe();
        }
        this.profileLoading = false;
        input.value = '';
      },
      error: (err) => {
        this.profileError = err.error?.message ?? 'Erreur lors de l’envoi.';
        this.profileLoading = false;
      },
    });
  }
}
