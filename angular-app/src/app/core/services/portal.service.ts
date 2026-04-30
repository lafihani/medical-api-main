import { Injectable, inject } from '@angular/core';
import { Router } from '@angular/router';

@Injectable({ providedIn: 'root' })
export class PortalService {
  private router = inject(Router);

  /** Segment d’URL du portail : admin, doctor, lab ou accountant */
  seg(): 'admin' | 'doctor' | 'nurse' | 'secretary' | 'lab' | 'accountant' {
    const path = this.router.url.split('?')[0];
    const m = path.match(/^\/(admin|doctor|nurse|secretary|lab|accountant)(\/|$)/);
    return (m?.[1] as 'admin' | 'doctor' | 'nurse' | 'secretary' | 'lab' | 'accountant') ?? 'doctor';
  }

  prefix(): string {
    return `/${this.seg()}`;
  }
}
