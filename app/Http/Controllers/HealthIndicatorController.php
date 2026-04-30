<?php

namespace App\Http\Controllers;

use App\Models\HealthIndicator;
use App\Models\Patient;
use App\Services\AlertService;
use App\Services\BillingItemService;
use App\Services\NotificationService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Validator;

class HealthIndicatorController extends Controller
{
    protected $alertService;

    public function __construct(AlertService $alertService)
    {
        $this->alertService = $alertService;
    }

    /**
     * Display a listing of health indicators.
     * Doctors and admins see indicators for their patients, patients see their own.
     */
    public function index(Request $request)
    {
        $user = Auth::user();

        if ($user->isAdmin() || $user->isDoctor() || (method_exists($user, 'isNurse') && $user->isNurse())) {
            $query = HealthIndicator::with('patient.user');

            // Filter by patient if specified
            if ($request->has('patient_id')) {
                $query->where('patient_id', $request->patient_id);
            }

            // Infirmier : uniquement les patients assignés
            if (method_exists($user, 'isNurse') && $user->isNurse()) {
                // Infirmier : accès à tous les patients (lecture)
            }

            $indicators = $query->orderBy('recorded_at', 'desc')->get();
        } else {
            // Patient sees their own indicators
            $patient = Patient::where('user_id', $user->id)->first();
            if ($patient) {
                $indicators = HealthIndicator::where('patient_id', $patient->id)
                    ->with('patient.user')
                    ->orderBy('recorded_at', 'desc')
                    ->get();
            } else {
                $indicators = [];
            }
        }

        return response()->json([
            'success' => true,
            'data' => $indicators
        ]);
    }

    /**
     * Store a newly created health indicator.
     * Doctors/Admins: any patient. Patients: only their own record (saisie temp/douleur depuis l'app mobile).
     */
    public function store(Request $request, NotificationService $notifications)
    {
        $user = Auth::user();

        $rules = [
            'patient_id' => 'required|exists:patients,id',
            'pain_level' => 'required|integer|min:0|max:10',
            'temperature' => 'required|numeric|min:30|max:45',
            'dressing_status' => 'sometimes|string|in:Good,Needs Change,Infected',
            'recorded_at' => 'nullable|date',
        ];

        if ($user->isDoctor() || $user->isAdmin()) {
            // Médecin/Admin : dressing_status requis
            $rules['dressing_status'] = 'required|string|in:Good,Needs Change,Infected';
        }

        $validator = Validator::make($request->all(), $rules);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Validation error',
                'errors' => $validator->errors()
            ], 422);
        }

        $patientId = (int) $request->patient_id;

        if ($user->isPatient()) {
            $patient = Patient::where('user_id', $user->id)->first();
            if (!$patient || $patient->id !== $patientId) {
                return response()->json([
                    'success' => false,
                    'message' => 'Unauthorized'
                ], 403);
            }
        } elseif (method_exists($user, 'isNurse') && $user->isNurse()) {
            // Infirmier : accès à tous les patients (écriture des constantes / suivi)
        } elseif (!$user->isDoctor() && !$user->isAdmin()) {
            return response()->json([
                'success' => false,
                'message' => 'Unauthorized'
            ], 403);
        }

        $dressingStatus = $request->dressing_status ?? 'Good';

        $indicator = HealthIndicator::create([
            'patient_id' => $patientId,
            'pain_level' => $request->pain_level,
            'temperature' => $request->temperature,
            'dressing_status' => $dressingStatus,
            'recorded_at' => $request->recorded_at ?? now(),
        ]);

        // Facturation automatique (acte infirmier/médecin): suivi / constantes.
        if ($user && ($user->isDoctor() || (method_exists($user, 'isNurse') && $user->isNurse()))) {
            $label = 'Visite / constantes • ' . $indicator->temperature . '°C, douleur ' . $indicator->pain_level . '/10';
            app(BillingItemService::class)->createAutoPriced(
                $patientId,
                'visit',
                $label,
                $user->id,
                $indicator->recorded_at ? \Carbon\Carbon::parse($indicator->recorded_at) : now(),
                HealthIndicator::class,
                (int) $indicator->id
            );
        }

        $base = [
            'patient_id' => $patientId,
            'channel' => 'staff_web',
            'type' => 'patient.health_indicator_recorded',
            'title' => 'Constantes enregistrées',
            'body' => 'Température: ' . $indicator->temperature . ' °C • Douleur: ' . $indicator->pain_level . '/10',
            'priority' => 'normal',
            'data' => [
                'patient_id' => $patientId,
                'health_indicator_id' => $indicator->id,
            ],
            'created_by_user_id' => $user?->id,
            'recipient_user_id' => null,
        ];
        foreach (['admin', 'doctor', 'nurse'] as $audience) {
            $notifications->broadcastToAudience(array_merge($base, ['audience' => $audience]));
        }

        // Check for alerts
        $alert = $this->alertService->checkAndCreateAlert($indicator);

        $response = [
            'success' => true,
            'message' => 'Health indicator recorded successfully',
            'data' => $indicator->load('patient.user')
        ];

        if ($alert) {
            $alertBase = [
                'patient_id' => $patientId,
                'channel' => 'staff_web',
                'type' => 'patient.alert_created',
                'title' => 'Alerte patient',
                'body' => $alert->message,
                'priority' => $alert->priority ?? 'urgent',
                'data' => [
                    'patient_id' => $patientId,
                    'alert_id' => $alert->id,
                    'indicator_type' => $alert->indicator_type,
                    'value' => $alert->value,
                ],
                'created_by_user_id' => $user?->id,
                'recipient_user_id' => null,
            ];
            foreach (['admin', 'doctor', 'nurse'] as $audience) {
                $notifications->broadcastToAudience(array_merge($alertBase, ['audience' => $audience]));
            }

            $response['alert'] = $alert;
            $response['message'] .= ' Alert generated due to abnormal readings.';
        }

        return response()->json($response, 201);
    }

    /**
     * Display the specified health indicator.
     */
    public function show(string $id)
    {
        $user = Auth::user();
        $indicator = HealthIndicator::with('patient.user')->find($id);

        if (!$indicator) {
            return response()->json([
                'success' => false,
                'message' => 'Health indicator not found'
            ], 404);
        }

        // Check permissions
        if (
            !$user->isAdmin()
            && !$user->isDoctor()
            && !(method_exists($user, 'isNurse') && $user->isNurse())
            && $indicator->patient->user_id !== $user->id
        ) {
            return response()->json([
                'success' => false,
                'message' => 'Unauthorized'
            ], 403);
        }

        return response()->json([
            'success' => true,
            'data' => $indicator
        ]);
    }

    /**
     * Update the specified health indicator.
     * Only doctors and admins can update.
     */
    public function update(Request $request, string $id)
    {
        $user = Auth::user();

        if (!$user->isDoctor() && !$user->isAdmin()) {
            return response()->json([
                'success' => false,
                'message' => 'Unauthorized'
            ], 403);
        }

        $indicator = HealthIndicator::find($id);

        if (!$indicator) {
            return response()->json([
                'success' => false,
                'message' => 'Health indicator not found'
            ], 404);
        }

        $validator = Validator::make($request->all(), [
            'pain_level' => 'sometimes|integer|min:0|max:10',
            'temperature' => 'sometimes|numeric|min:30|max:45',
            'dressing_status' => 'sometimes|string|in:Clean,Dirty,Infected',
            'recorded_at' => 'nullable|date',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'success' => false,
                'message' => 'Validation error',
                'errors' => $validator->errors()
            ], 422);
        }

        $indicator->update($request->only(['pain_level', 'temperature', 'dressing_status', 'recorded_at']));

        // Check for alerts after update
        $alert = $this->alertService->checkAndCreateAlert($indicator);

        $response = [
            'success' => true,
            'message' => 'Health indicator updated successfully',
            'data' => $indicator->load('patient.user')
        ];

        if ($alert) {
            $response['alert'] = $alert;
            $response['message'] .= ' Alert generated due to abnormal readings.';
        }

        return response()->json($response);
    }

    /**
     * Remove the specified health indicator.
     * Only admins can delete indicators.
     */
    public function destroy(string $id)
    {
        $user = Auth::user();

        if (!$user->isAdmin()) {
            return response()->json([
                'success' => false,
                'message' => 'Unauthorized'
            ], 403);
        }

        $indicator = HealthIndicator::find($id);

        if (!$indicator) {
            return response()->json([
                'success' => false,
                'message' => 'Health indicator not found'
            ], 404);
        }

        $indicator->delete();

        return response()->json([
            'success' => true,
            'message' => 'Health indicator deleted successfully'
        ]);
    }
}
