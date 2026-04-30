import { inject } from '@angular/core';
import { Router, CanActivateFn } from '@angular/router';
import { AuthService } from '../services/auth.service';

export function roleGuard(roles: string[]): CanActivateFn {
  return () => {
    const auth = inject(AuthService);
    const router = inject(Router);
    if (!auth.isAuthenticated()) {
      router.navigate(['/login']);
      return false;
    }
    const user = auth.user();
    const role = (user?.role ?? '').toString();
    const ok = roles.some((r) => r.toLowerCase() === role.toLowerCase());
    if (user && ok) return true;
    const r = user?.role;
    if (r === 'Admin') router.navigate(['/admin/dashboard']);
    else if (r === 'Doctor') router.navigate(['/doctor/dashboard']);
    else if (r === 'Nurse') router.navigate(['/nurse/dashboard']);
    else if (r === 'Secretary') router.navigate(['/secretary/dashboard']);
    else if (r === 'Laboratory') router.navigate(['/lab/dashboard']);
    else if (r === 'Accountant') router.navigate(['/accountant/dashboard']);
    else if (r === 'Patient') router.navigate(['/patient-use-mobile']);
    else router.navigate(['/login']);
    return false;
  };
}
