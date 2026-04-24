<?php

namespace App\Http\Controllers;

use App\Models\Patient;
use App\Models\User;
use App\Services\NotificationService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Validator;

class PatientController extends Controller
{
    private const ADMIN_FIELDS = ['first_name', 'last_name', 'age', 'gender', 'phone', 'address'];

    private const DOCTOR_FIELDS = [
        'medical_history',
        'diagnosis',
        'current_illness',
        'prescribed_treatment',
        'doctor_observations',
        'pre_op_report',
        'post_op_report',
    ];

    private const BILLING_FIELDS = [
        'admission_at',
        'discharge_at',
        'billing_notes',
        'billing_total_due',
        'billing_breakdown',
    ];

    /**
     * Display a listing of patients.
     */
    public function index()
    {
        $user = Auth::user();

        if ($user->isAdmin() || $user->isLaboratory() || $user->isAccountant()) {
            $patients = Patient::with(['user', 'assignedDoctor:id,name,username'])->get();
        } elseif ($user->isDoctor()) {
            $patients = Patient::with(['user', 'assignedDoctor:id,name,username'])
                ->where('assigned_doctor_id', $user->id)
                ->get();
        } else {
            $patient = Patient::where('user_id', $user->id)->with(['user', 'assignedDoctor:id,name,username'])->first();
            $patients = $patient ? [$patient] : [];
        }

        return response()->json([
            'success' => true,
            'data' => $patients,
        ]);
    }

    /**
     * Comptes patients sans fiche (réservé à l'admin).
     */
    public function usersForAssignment()
    {
        $user = Auth::user();
        if (!$user->isAdmin()) {
            return response()->json(['success' => false, 'message' => 'Unauthorized'], 403);
        }

        $patientUserIds = Patient::pluck('user_id')->toArray();
        $users = User::where('role', 'Patient')
            ->whereNotIn('id', $patientUserIds)
            ->select('id', 'name', 'username', 'email')
            ->orderBy('name')
            ->get();

        return response()->json(['success' => true, 'data' => $users]);
    }

    /**
     * Création fiche patient : coordonnées administratives — réservé à l'admin.
     */
    public function store(Request $request)
    {
        $user = Auth::user();

        if (!$user->isAdmin()) {
            return response()->json([
                'success' => false,
                'message' => 'Unauthorized. Only Admin can register patient records.',
            ], 403);
        }

        $hasUserId = $request->filled('user_id') && (int) $request->user_id > 0;
        $newUser = $request->input('new_user');
        $hasNewUser = is_array($newUser) && ! empty(array_filter($newUser, fn ($v) => $v !== null && $v !== ''));

        if ($hasUserId && $hasNewUser) {
            return response()->json([
                'success' => false,
                'message' => 'Validation error',
                'errors' => ['user' => ['Indiquez soit un compte existant (user_id), soit new_user, pas les deux.']],
            ], 422);
        }

        if (! $hasUserId && ! $hasNewUser) {
            return response()->json([
                'success' => false,
                'message' => 'Validation error',
                'errors' => ['user_id' => ['Sélectionnez un compte patient existant ou créez-en un (new_user).']],
            ], 422);
        }

        $rules = [
            'user_id' => 'nullable|exists:users,id',
            'first_name' => 'nullable|string|max:255',
            'last_name' => 'nullable|string|max:255',
            'age' => 'required|integer|min:0|max:150',
            'gender' => 'required|string|in:Male,Female,Other',
            'phone' => 'nullable|string|max:50',
            'address' => 'nullable|string',
        ];

        if ($hasNewUser) {
            $rules['new_user'] = 'required|array';
            $rules['new_user.name'] = 'required|string|max:255';
            $rules['new_user.username'] = 'required|string|max:255|unique:users,username';
            $rules['new_user.email'] = 'required|string|email|max:255|unique:users,email';
            $rules['new_user.password'] = ['required', 'string', 'min:8', 'regex:/^(?=.*[a-zA-Z])(?=.*\d).+$/'];
            $rules['new_user.password_confirmation'] = 'required|string';
        }

        $validator = Validator::make($request->all(), $rules, [
            'new_user.password.regex' => 'Le mot de passe doit contenir au moins une lettre et un chiffre.',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Validation error',
                'errors' => $validator->errors(),
            ], 422);
        }

        if ($hasNewUser && $request->input('new_user.password') !== $request->input('new_user.password_confirmation')) {
            return response()->json([
                'success' => false,
                'message' => 'Validation error',
                'errors' => ['new_user.password_confirmation' => ['Les mots de passe ne correspondent pas.']],
            ], 422);
        }

        if ($hasUserId) {
            if (Patient::where('user_id', $request->user_id)->exists()) {
                return response()->json([
                    'success' => false,
                    'message' => 'Patient record already exists for this user',
                ], 409);
            }
        }

        $patient = DB::transaction(function () use ($request, $hasNewUser, $hasUserId) {
            $userId = $hasUserId ? (int) $request->user_id : null;

            if ($hasNewUser) {
                $u = User::create([
                    'name' => $request->input('new_user.name'),
                    'username' => $request->input('new_user.username'),
                    'email' => $request->input('new_user.email'),
                    'password' => $request->input('new_user.password'),
                    'role' => 'Patient',
                ]);
                $userId = $u->id;
            }

            return Patient::create(array_merge(
                $request->only(self::ADMIN_FIELDS),
                ['user_id' => $userId, 'status' => 'admitted']
            ));
        });

        return response()->json([
            'success' => true,
            'message' => 'Patient created successfully',
            'data' => $patient->load('user'),
        ], 201);
    }

    /**
     * Admin : envoyer une notification urgente au médecin + infirmier (espaces dédiés).
     * Côté patient : une notification d'information est ajoutée dans l'app mobile.
     */
    public function urgentNotify(Request $request, string $id, NotificationService $notifications)
    {
        $user = Auth::user();
        if (! $user || ! $user->isAdmin()) {
            return response()->json(['success' => false, 'message' => 'Unauthorized'], 403);
        }

        $patient = Patient::with(['user', 'assignedDoctor', 'assignedNurse'])->find($id);
        if (! $patient) {
            return response()->json(['success' => false, 'message' => 'Patient not found'], 404);
        }

        $validated = Validator::make($request->all(), [
            'message' => 'required|string|max:1000',
        ])->validate();

        $title = 'Alerte urgente : intervention requise';
        $body = $validated['message'];

        // Staff web: espace Médecin (doctor) et espace Infirmier (nurse)
        $base = [
            'patient_id' => $patient->id,
            'channel' => 'staff_web',
            'type' => 'patient.arrival_urgent',
            'title' => $title,
            'body' => $body,
            'priority' => 'urgent',
            'data' => [
                'patient_id' => $patient->id,
                'room_number' => $patient->room_number,
                'bed_number' => $patient->bed_number,
            ],
            'created_by_user_id' => $user->id,
        ];

        // Médecin: si un médecin est assigné → notification ciblée, sinon broadcast à tous les doctors
        if ($patient->assignedDoctor) {
            $notifications->notifyUser($patient->assignedDoctor, array_merge($base, [
                'audience' => 'doctor',
            ]));
        } else {
            $notifications->broadcastToAudience(array_merge($base, [
                'audience' => 'doctor',
                'recipient_user_id' => null,
            ]));
        }

        // Infirmier: si un infirmier est assigné → notification ciblée, sinon broadcast à tous les nurses
        if ($patient->assignedNurse) {
            $notifications->notifyUser($patient->assignedNurse, array_merge($base, [
                'audience' => 'nurse',
            ]));
        } else {
            $notifications->broadcastToAudience(array_merge($base, [
                'audience' => 'nurse',
                'recipient_user_id' => null,
            ]));
        }

        // Patient mobile (info, pas "urgent staff")
        $notifications->notifyPatient($patient, [
            'type' => 'patient.care_started',
            'title' => 'Votre prise en charge commence',
            'body' => 'L’équipe médicale a été informée et interviendra dans les plus brefs délais.',
            'priority' => 'normal',
            'data' => [
                'patient_id' => $patient->id,
            ],
            'created_by_user_id' => $user->id,
        ]);

        return response()->json(['success' => true, 'message' => 'Notifications envoyées.']);
    }

    /**
     * Display the specified patient.
     */
    public function show(string $id)
    {
        $user = Auth::user();
        $patient = Patient::with([
            'user',
            'assignedDoctor:id,name,username',
            'operations.doctor',
            'healthIndicators',
            'alerts',
            'reports',
            'labDocuments.uploader',
        ])->find($id);

        if (!$patient) {
            return response()->json([
                'success' => false,
                'message' => 'Patient not found',
            ], 404);
        }

        if ($user->isLaboratory()) {
            return response()->json([
                'success' => true,
                'data' => $patient,
            ]);
        }

        if ($user->isDoctor() && (int) $patient->assigned_doctor_id !== (int) $user->id) {
            return response()->json([
                'success' => false,
                'message' => 'Unauthorized',
            ], 403);
        }

        if (!$user->isAdmin() && !$user->isDoctor() && !$user->isAccountant() && $patient->user_id !== $user->id) {
            return response()->json([
                'success' => false,
                'message' => 'Unauthorized',
            ], 403);
        }

        if ($user->isAdmin() || $user->isDoctor() || $user->isAccountant()
            || ($user->isPatient() && $patient->user_id === $user->id)) {
            $this->ensureQrToken($patient);
        }

        return response()->json([
            'success' => true,
            'data' => $patient->fresh()->load([
                'user',
                'assignedDoctor:id,name,username',
                'operations.doctor',
                'healthIndicators',
                'alerts',
                'reports',
                'labDocuments.uploader',
            ]),
        ]);
    }

    /**
     * Génère un jeton durable pour le QR code du dossier (consultation publique contrôlée).
     */
    private function ensureQrToken(Patient $patient): void
    {
        if (! empty($patient->qr_public_token)) {
            return;
        }
        $patient->forceFill(['qr_public_token' => bin2hex(random_bytes(32))])->save();
    }

    /**
     * Update : admin = coordonnées uniquement ; médecin = dossier médical / état clinique.
     */
    public function update(Request $request, string $id)
    {
        $user = Auth::user();
        $patient = Patient::find($id);

        if (!$patient) {
            return response()->json([
                'success' => false,
                'message' => 'Patient not found',
            ], 404);
        }

        if ($user->isAdmin()) {
            $validator = Validator::make($request->all(), [
                'first_name' => 'nullable|string|max:255',
                'last_name' => 'nullable|string|max:255',
                'age' => 'sometimes|integer|min:0|max:150',
                'gender' => 'sometimes|string|in:Male,Female,Other',
                'phone' => 'nullable|string|max:50',
                'address' => 'nullable|string',
                'admission_at' => 'nullable|date',
                'discharge_at' => 'nullable|date',
                'billing_notes' => 'nullable|string',
                'billing_total_due' => 'nullable|numeric|min:0',
                'billing_breakdown' => 'nullable|array',
                'billing_breakdown.*.label' => 'nullable|string|max:255',
                'billing_breakdown.*.amount' => 'nullable|numeric|min:0',
            ]);

            if ($validator->fails()) {
                return response()->json([
                    'success' => false,
                    'message' => 'Validation error',
                    'errors' => $validator->errors(),
                ], 422);
            }

            $patient->update($request->only(array_merge(self::ADMIN_FIELDS, self::BILLING_FIELDS)));

            return response()->json([
                'success' => true,
                'message' => 'Patient updated successfully',
                'data' => $patient->load(['user', 'assignedDoctor:id,name,username']),
            ]);
        }

        if ($user->isDoctor()) {
            if ((int) $patient->assigned_doctor_id !== (int) $user->id) {
                return response()->json([
                    'success' => false,
                    'message' => 'Unauthorized',
                ], 403);
            }

            $validator = Validator::make($request->all(), [
                'medical_history' => 'nullable|string',
                'diagnosis' => 'nullable|string',
                'current_illness' => 'nullable|string',
                'prescribed_treatment' => 'nullable|string',
                'doctor_observations' => 'nullable|string',
                'pre_op_report' => 'nullable|string',
                'post_op_report' => 'nullable|string',
            ]);

            if ($validator->fails()) {
                return response()->json([
                    'success' => false,
                    'message' => 'Validation error',
                    'errors' => $validator->errors(),
                ], 422);
            }

            $patient->update($request->only(self::DOCTOR_FIELDS));

            return response()->json([
                'success' => true,
                'message' => 'Patient updated successfully',
                'data' => $patient->load('user'),
            ]);
        }

        return response()->json([
            'success' => false,
            'message' => 'Unauthorized. Only Admin (coordinates) or Doctor (medical record) can update.',
        ], 403);
    }

    /**
     * Admin : assigner un médecin principal à un patient.
     */
    public function assignDoctor(Request $request, string $id)
    {
        $user = Auth::user();
        if (! $user || ! $user->isAdmin()) {
            return response()->json(['success' => false, 'message' => 'Unauthorized'], 403);
        }

        $patient = Patient::find($id);
        if (! $patient) {
            return response()->json(['success' => false, 'message' => 'Patient not found'], 404);
        }

        $validator = Validator::make($request->all(), [
            'assigned_doctor_id' => 'nullable|exists:users,id',
        ]);
        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Validation error',
                'errors' => $validator->errors(),
            ], 422);
        }

        $doctorId = $request->input('assigned_doctor_id');
        if ($doctorId !== null) {
            $doc = User::find((int) $doctorId);
            if (! $doc || ! $doc->isDoctor()) {
                return response()->json([
                    'success' => false,
                    'message' => 'Validation error',
                    'errors' => ['assigned_doctor_id' => ['Le médecin sélectionné est invalide.']],
                ], 422);
            }
        }

        $patient->forceFill([
            'assigned_doctor_id' => $doctorId ? (int) $doctorId : null,
            'assigned_at' => $doctorId ? now() : null,
        ])->save();

        return response()->json([
            'success' => true,
            'message' => 'Assignment updated',
            'data' => $patient->fresh()->load(['user', 'assignedDoctor:id,name,username']),
        ]);
    }

    /**
     * Remove the specified patient.
     */
    public function destroy(string $id)
    {
        $user = Auth::user();

        if (!$user->isAdmin()) {
            return response()->json([
                'success' => false,
                'message' => 'Unauthorized',
            ], 403);
        }

        $patient = Patient::find($id);

        if (!$patient) {
            return response()->json([
                'success' => false,
                'message' => 'Patient not found',
            ], 404);
        }

        $patient->delete();

        return response()->json([
            'success' => true,
            'message' => 'Patient deleted successfully',
        ]);
    }
}
