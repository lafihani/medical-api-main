import { HttpInterceptorFn, HttpErrorResponse } from '@angular/common/http';
import { inject } from '@angular/core';
import { Router } from '@angular/router';
import { catchError, throwError } from 'rxjs';
import { AuthService } from '../services/auth.service';

export const unauthorizedInterceptor: HttpInterceptorFn = (req, next) => {
  const router = inject(Router);
  const auth = inject(AuthService);
  return next(req).pipe(
    catchError((err: HttpErrorResponse) => {
      if (err.status === 401) {
        // Nettoyer la session locale et rediriger vers la connexion.
        // Important : ne pas invalider le token côté serveur sur 401 (sinon déconnexion en cascade web/mobile).
        auth.clearLocalSession();
        router.navigate(['/login']);
      }
      return throwError(() => err);
    })
  );
};
