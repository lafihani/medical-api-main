<?php

namespace App\Http\Controllers;

use App\Models\InventoryMovement;
use App\Models\Operation;
use App\Models\Patient;
use App\Models\Payment;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;

class DashboardController extends Controller
{
    /**
     * Statistiques pour le dashboard (patients, médecins, rendez-vous/opérations, alertes).
     */
    public function stats(Request $request)
    {
        $user = Auth::user();

        if (!$user->isAdmin() && !$user->isDoctor()) {
            return response()->json(['success' => false, 'message' => 'Unauthorized'], 403);
        }

        $patientsCount = Patient::count();
        $doctorsCount = User::where('role', 'Doctor')->count();
        $operationsCount = Operation::count();
        $alertsCount = \App\Models\Alert::where('status', '!=', 'acknowledged')->count();

        return response()->json([
            'success' => true,
            'data' => [
                'patients' => $patientsCount,
                'doctors' => $doctorsCount,
                'appointments' => $operationsCount,
                'alerts' => $alertsCount,
            ],
        ]);
    }

    /**
     * Données pour le graphique (évolution sur les 30 derniers jours).
     */
    public function chartData(Request $request)
    {
        $user = Auth::user();

        if (!$user->isAdmin() && !$user->isDoctor()) {
            return response()->json(['success' => false, 'message' => 'Unauthorized'], 403);
        }

        $days = (int) $request->get('days', 30);
        $days = min(max($days, 7), 90);

        $start = now()->subDays($days);

        $operationsByDay = Operation::query()
            ->where('operation_date', '>=', $start->format('Y-m-d'))
            ->select(DB::raw('DATE(operation_date) as date'), DB::raw('COUNT(*) as count'))
            ->groupBy('date')
            ->orderBy('date')
            ->pluck('count', 'date')
            ->toArray();

        $labels = [];
        $values = [];
        for ($i = $days - 1; $i >= 0; $i--) {
            $d = now()->subDays($i)->format('Y-m-d');
            $labels[] = \Carbon\Carbon::parse($d)->translatedFormat('d M');
            $values[] = $operationsByDay[$d] ?? 0;
        }

        return response()->json([
            'success' => true,
            'data' => [
                'labels' => $labels,
                'consultations' => $values,
            ],
        ]);
    }

    /**
     * Rendez-vous récents (opérations) pour le tableau du dashboard.
     */
    public function recentAppointments(Request $request)
    {
        $user = Auth::user();

        if (!$user->isAdmin() && !$user->isDoctor()) {
            return response()->json(['success' => false, 'message' => 'Unauthorized'], 403);
        }

        $limit = min((int) $request->get('limit', 10), 50);
        $operations = Operation::with(['patient.user', 'doctor'])
            ->orderBy('operation_date', 'desc')
            ->limit($limit)
            ->get();

        return response()->json([
            'success' => true,
            'data' => $operations,
        ]);
    }

    /**
     * Liste des médecins (pour la page Doctors).
     */
    public function doctors()
    {
        $user = Auth::user();

        if (!$user->isAdmin() && !$user->isDoctor()) {
            return response()->json(['success' => false, 'message' => 'Unauthorized'], 403);
        }

        $doctors = User::where('role', 'Doctor')
            ->orderBy('name')
            ->get();

        return response()->json([
            'success' => true,
            'data' => $doctors,
        ]);
    }

    /**
     * Statistiques patients entrants / sortants sur une période (admin, comptable).
     */
    public function admissionsStats(Request $request)
    {
        $user = Auth::user();
        if (! $user->isAdmin() && ! $user->isAccountant()) {
            return response()->json(['success' => false, 'message' => 'Unauthorized'], 403);
        }

        $from = $request->get('from') ? \Carbon\Carbon::parse($request->get('from'))->startOfDay() : now()->startOfMonth();
        $to = $request->get('to') ? \Carbon\Carbon::parse($request->get('to'))->endOfDay() : now()->endOfDay();

        $entrants = Patient::query()
            ->whereNotNull('admission_at')
            ->whereBetween('admission_at', [$from, $to])
            ->count();

        $sortants = Patient::query()
            ->whereNotNull('discharge_at')
            ->whereBetween('discharge_at', [$from, $to])
            ->count();

        return response()->json([
            'success' => true,
            'data' => [
                'from' => $from->toIso8601String(),
                'to' => $to->toIso8601String(),
                'entrants' => $entrants,
                'sortants' => $sortants,
            ],
        ]);
    }

    /**
     * Vue financière : entrées (paiements patients), sorties (achats stock entrée « in »),
     * valeur sorties stock « out », et solde estimé sur la période (admin + comptable).
     */
    public function financialOverview(Request $request)
    {
        $user = Auth::user();
        if (! $user->isAdmin() && ! $user->isAccountant()) {
            return response()->json(['success' => false, 'message' => 'Unauthorized'], 403);
        }

        $from = $request->get('from') ? \Carbon\Carbon::parse($request->get('from'))->startOfDay() : now()->startOfMonth();
        $to = $request->get('to') ? \Carbon\Carbon::parse($request->get('to'))->endOfDay() : now()->endOfDay();

        $paymentsIn = (float) Payment::query()
            ->whereNotNull('paid_at')
            ->whereBetween('paid_at', [$from, $to])
            ->sum('amount');

        /** Achats / réceptions : argent sorti pour le stock */
        $inventoryPurchasesOut = (float) InventoryMovement::query()
            ->where('direction', 'in')
            ->whereBetween('movement_date', [$from->toDateString(), $to->toDateString()])
            ->sum('total_value');

        /** Consommations : valeur estimée (non forcément cash) */
        $inventoryConsumptionValue = (float) InventoryMovement::query()
            ->where('direction', 'out')
            ->whereBetween('movement_date', [$from->toDateString(), $to->toDateString()])
            ->sum('total_value');

        $netCashLike = round($paymentsIn - $inventoryPurchasesOut, 2);

        $paymentsByPatient = Payment::query()
            ->whereNotNull('paid_at')
            ->whereBetween('paid_at', [$from, $to])
            ->selectRaw('patient_id, SUM(amount) as total_paid')
            ->groupBy('patient_id')
            ->get();

        $patientIds = $paymentsByPatient->pluck('patient_id')->filter()->unique()->values();
        $patients = Patient::with('user')->whereIn('id', $patientIds)->get()->keyBy('id');

        $byClient = $paymentsByPatient->map(function ($row) use ($patients) {
            $p = $patients->get($row->patient_id);

            return [
                'patient_id' => $row->patient_id,
                'total_paid' => round((float) $row->total_paid, 2),
                'patient_name' => $p?->user?->name,
            ];
        })->values();

        return response()->json([
            'success' => true,
            'data' => [
                'from' => $from->toIso8601String(),
                'to' => $to->toIso8601String(),
                'cash_in_from_patients' => round($paymentsIn, 2),
                'cash_out_inventory_purchases' => round($inventoryPurchasesOut, 2),
                'inventory_consumption_value' => round($inventoryConsumptionValue, 2),
                /** Entrées caisse patients − achats stock (entrées « in ») */
                'net_estimated' => $netCashLike,
                /** P&L simple : revenus patients − achats − valeur consommée */
                'profit_loss_simple' => round($paymentsIn - $inventoryPurchasesOut - $inventoryConsumptionValue, 2),
                'payments_by_patient' => $byClient,
            ],
        ]);
    }
}
