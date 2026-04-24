import { Component, OnInit, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import { AbstractControl, FormBuilder, FormsModule, ReactiveFormsModule, ValidationErrors, ValidatorFn, Validators } from '@angular/forms';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { ApiService } from '../../../core/services/api.service';
import { AuthService } from '../../../core/services/auth.service';
import { AppTranslateService } from '../../../core/services/translate.service';
import { PortalService } from '../../../core/services/portal.service';
import { Patient, Operation } from '../../../core/models/patient.model';
import { User } from '../../../core/models/user.model';

/**
 * Fiche administrative patient : coordonnées + compte mobile (réservé à l’admin).
 * Les données médicales sont saisies par le médecin depuis le suivi patient.
 */
@Component({
  selector: 'app-patient-form',
  standalone: true,
  imports: [CommonModule, FormsModule, ReactiveFormsModule, RouterLink],
  templateUrl: './patient-form.component.html',
  styleUrl: './patient-form.component.scss',
})
export class PatientFormComponent implements OnInit {
  private fb = inject(FormBuilder);
  private route = inject(ActivatedRoute);
  private router = inject(Router);
  private api = inject(ApiService);
  private translate = inject(AppTranslateService);
  auth = inject(AuthService);
  portal = inject(PortalService);

  isEdit = false;
  id: number | null = null;
  firstOperation: Operation | null = null;

  form = this.fb.nonNullable.group({
    user_id: [0, [Validators.required, Validators.min(1)]],
    first_name: [''],
    last_name: [''],
    age: [0, [Validators.required, Validators.min(0), Validators.max(150)]],
    gender: ['Male', Validators.required],
    phone: [''],
    address: [''],
  });

  operationForm = this.fb.nonNullable.group({
    operation_type: [''],
    operation_date: [''],
    operation_notes: [''],
  });

  error = '';
  loading = false;
  users: { id: number; name: string; username: string }[] = [];
  doctors: User[] = [];
  selectedDoctorId: number | null = null;
  creationMode: 'existing' | 'new' = 'existing';

  newUserForm = this.fb.nonNullable.group(
    {
      name: ['', Validators.required],
      username: ['', Validators.required],
      email: ['', [Validators.required, Validators.email]],
      password: ['', [Validators.required, Validators.minLength(8), patientFormPasswordRules]],
      password_confirmation: ['', Validators.required],
    },
    { validators: [patientFormPasswordsMatch] },
  );

  ngOnInit(): void {
    const idParam = this.route.snapshot.paramMap.get('id');
    if (idParam && idParam !== 'new') {
      this.isEdit = true;
      this.id = +idParam;
      this.api.getPatient(this.id).subscribe({
        next: (r) => {
          const p = r.data;
          this.form.patchValue({
            user_id: p.user_id,
            first_name: p.first_name ?? '',
            last_name: p.last_name ?? '',
            age: p.age,
            gender: p.gender,
            phone: p.phone ?? '',
            address: p.address ?? '',
          });
          const ops = p.operations ?? [];
          this.firstOperation = ops.length > 0 ? ops[0] : null;
          if (this.firstOperation) {
            const d = this.firstOperation.operation_date;
            const dateStr = d ? (d.includes('T') ? d.slice(0, 10) : d.slice(0, 10)) : '';
            this.operationForm.patchValue({
              operation_type: this.firstOperation.operation_type ?? '',
              operation_date: dateStr,
              operation_notes: this.firstOperation.notes ?? '',
            });
          }
          this.selectedDoctorId = (p as unknown as { assigned_doctor_id?: number | null }).assigned_doctor_id ?? null;
        },
        error: () => (this.error = 'Patient non trouvé'),
      });

      // admin: charger liste médecins pour l’assignation
      if (this.auth.isAdmin()) {
        this.api.getDoctors().subscribe({
          next: (dr) => (this.doctors = dr.data ?? []),
          error: () => (this.doctors = []),
        });
      }
    } else {
      this.api.getUsersForAssignment().subscribe({
        next: (r) => (this.users = r.data ?? []),
        error: () => (this.users = []),
      });
      this.auth.refreshUser().subscribe();
      this.setCreationMode('existing');
    }
  }

  saveAssignment(): void {
    if (!this.auth.isAdmin() || !this.id || this.loading) return;
    this.loading = true;
    this.error = '';
    this.api.adminAssignPatientDoctor(this.id, this.selectedDoctorId ?? null).subscribe({
      next: () => {
        this.loading = false;
      },
      error: (err) => {
        this.error = this.formatApiError(err);
        this.loading = false;
      },
    });
  }

  setCreationMode(mode: 'existing' | 'new'): void {
    this.creationMode = mode;
    const uid = this.form.get('user_id');
    if (mode === 'existing') {
      uid?.setValidators([Validators.required, Validators.min(1)]);
    } else {
      uid?.clearValidators();
      uid?.setValue(0);
    }
    uid?.updateValueAndValidity({ emitEvent: false });
  }

  getPatientPayload(): Partial<Patient> {
    const f = this.form.getRawValue();
    return {
      user_id: f.user_id,
      first_name: f.first_name || undefined,
      last_name: f.last_name || undefined,
      age: f.age,
      gender: f.gender,
      phone: f.phone || undefined,
      address: f.address || undefined,
    };
  }

  submit(): void {
    if (this.form.invalid || this.loading) return;
    this.error = '';
    this.loading = true;
    const body = this.getPatientPayload();
    const op = this.operationForm.getRawValue();
    const hasOperation = !!(op.operation_type?.trim() && op.operation_date);
    const seg = this.portal.seg();

    if (this.isEdit && this.id) {
      this.api.updatePatient(this.id, body).subscribe({
        next: () => {
          if (hasOperation && this.id) {
            this.upsertOperation(this.id, op, seg);
          } else {
            this.router.navigate(['/', seg, 'patients', this.id]);
          }
        },
        error: (err) => {
          this.error = this.formatApiError(err);
          this.loading = false;
        },
      });
    } else {
      if (this.creationMode === 'new') {
        const nu = this.newUserForm.getRawValue();
        if (!nu.name?.trim()) {
          const f = this.form.getRawValue();
          const combined = [f.first_name, f.last_name].filter(Boolean).join(' ').trim();
          if (combined) {
            this.newUserForm.patchValue({ name: combined });
          }
        }
        this.newUserForm.markAllAsTouched();
        if (this.newUserForm.invalid) {
          this.error = 'Vérifiez les champs du compte mobile (identifiant, e-mail, mot de passe).';
          this.loading = false;
          return;
        }
      }

      const payload = this.buildCreatePayload(body);
      this.api.createPatient(payload).subscribe({
        next: (r) => {
          const patientId = r.data.id;
          if (hasOperation && patientId) {
            this.upsertOperation(patientId, op, seg);
          } else {
            this.router.navigate(['/', seg, 'patients', patientId]);
          }
        },
        error: (err) => {
          this.error = this.formatApiError(err);
          this.loading = false;
        },
      });
    }
  }

  private buildCreatePayload(base: Partial<Patient>): Record<string, unknown> {
    const out: Record<string, unknown> = { ...base };
    if (this.creationMode === 'new') {
      delete out['user_id'];
      const nu = this.newUserForm.getRawValue();
      out['new_user'] = {
        name: nu.name.trim(),
        username: nu.username.trim(),
        email: nu.email.trim(),
        password: nu.password,
        password_confirmation: nu.password_confirmation,
      };
    }
    return out;
  }

  private formatApiError(err: { error?: { message?: string; errors?: Record<string, string[]> } }): string {
    const msg = this.translate.apiErrorMessage(err.error?.message);
    const errors = err.error?.errors;
    if (errors && typeof errors === 'object') {
      const lines = Object.entries(errors).flatMap(([field, msgs]) =>
        (Array.isArray(msgs) ? msgs : [String(msgs)]).map((m) => `${field}: ${m}`)
      );
      return lines.length ? lines.join('\n') : (msg ?? 'Erreur de validation');
    }
    return msg ?? 'Erreur';
  }

  private upsertOperation(
    patientId: number,
    op: { operation_type: string; operation_date: string; operation_notes: string },
    seg: 'admin' | 'doctor' | 'nurse' | 'lab' | 'accountant'
  ): void {
    const createPayload = {
      patient_id: patientId,
      operation_type: op.operation_type.trim(),
      operation_date: op.operation_date,
      notes: op.operation_notes || undefined,
    };
    const updatePayload = {
      operation_type: op.operation_type.trim(),
      operation_date: op.operation_date,
      notes: op.operation_notes || undefined,
    };
    if (this.firstOperation?.id) {
      this.api.updateOperation(this.firstOperation.id, updatePayload).subscribe({
        next: () => this.router.navigate(['/', seg, 'patients', patientId]),
        error: (err) => {
          this.error = err.error?.message ?? 'Erreur opération';
          this.loading = false;
        },
      });
    } else {
      this.api.createOperation(createPayload).subscribe({
        next: () => this.router.navigate(['/', seg, 'patients', patientId]),
        error: (err) => {
          this.error = err.error?.message ?? 'Erreur opération';
          this.loading = false;
        },
      });
    }
  }
}

function patientFormPasswordRules(control: AbstractControl): ValidationErrors | null {
  const v = String(control.value ?? '');
  if (v.length < 8) {
    return { passwordRules: true };
  }
  if (!/(?=.*[a-zA-Z])(?=.*\d)/.test(v)) {
    return { passwordRules: true };
  }
  return null;
}

const patientFormPasswordsMatch: ValidatorFn = (group: AbstractControl): ValidationErrors | null => {
  const p = group.get('password')?.value;
  const c = group.get('password_confirmation')?.value;
  if (p !== c) {
    return { passwordMismatch: true };
  }
  return null;
};
