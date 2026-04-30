<?php

namespace App\Http\Controllers;

use App\Models\Notification;
use App\Models\Patient;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;

class NotificationController extends Controller
{
    /**
     * Inbox notifications.
     * - Staff (web): voit les notifications de son audience (+ ciblées à lui).
     * - Patient (mobile): voit uniquement ses notifications.
     */
    public function index(Request $request)
    {
        $user = Auth::user();
        $q = Notification::query()->orderByDesc('created_at');

        if ($user->isPatient()) {
            $patient = Patient::where('user_id', $user->id)->first();
            if (!$patient) {
                return response()->json(['success' => true, 'data' => []]);
            }
            $q->where('audience', 'patient')
              ->where('channel', 'patient_mobile')
              ->where('patient_id', $patient->id);
        } else {
            $audience = $this->audienceForUser($user);

            // Optionnel: admin peut forcer une audience via query (?audience=doctor)
            if ($user->isAdmin() && $request->filled('audience')) {
                $aud = strtolower((string) $request->query('audience'));
                if (in_array($aud, ['admin','doctor','nurse','laboratory','accountant','patient'], true)) {
                    $audience = $aud;
                }
            }

            $q->where('channel', 'staff_web')
              ->where(function ($sub) use ($audience, $user) {
                  $sub->where('audience', $audience)
                      ->whereNull('recipient_user_id')
                      ->orWhere('recipient_user_id', $user->id);
              });
        }

        if ($request->filled('unread')) {
            $unread = filter_var($request->query('unread'), FILTER_VALIDATE_BOOL);
            if ($unread) {
                $q->whereNull('read_at');
            }
        }

        $items = $q->limit((int) ($request->query('limit', 50)))->get();

        return response()->json(['success' => true, 'data' => $items]);
    }

    public function markRead(string $id)
    {
        $n = Notification::find($id);
        if (!$n) {
            return response()->json(['success' => false, 'message' => 'Not found'], 404);
        }

        // Sécurité minimale: on autorise seulement si le user peut voir cette notification
        if (! $this->canAccess(Auth::user(), $n)) {
            return response()->json(['success' => false, 'message' => 'Unauthorized'], 403);
        }

        if (! $n->read_at) {
            $n->forceFill(['read_at' => now()])->save();
        }

        return response()->json(['success' => true, 'data' => $n->fresh()]);
    }

    public function acknowledge(string $id)
    {
        $n = Notification::find($id);
        if (!$n) {
            return response()->json(['success' => false, 'message' => 'Not found'], 404);
        }

        if (! $this->canAccess(Auth::user(), $n)) {
            return response()->json(['success' => false, 'message' => 'Unauthorized'], 403);
        }

        if (! $n->acknowledged_at) {
            $n->forceFill(['acknowledged_at' => now()])->save();
        }

        return response()->json(['success' => true, 'data' => $n->fresh()]);
    }

    private function audienceForUser($user): string
    {
        if ($user->isAdmin()) return 'admin';
        if ($user->isDoctor()) return 'doctor';
        if (method_exists($user, 'isNurse') && $user->isNurse()) return 'nurse';
        if (method_exists($user, 'isSecretary') && $user->isSecretary()) return 'secretary';
        if ($user->isLaboratory()) return 'laboratory';
        if ($user->isAccountant()) return 'accountant';
        return 'admin';
    }

    private function canAccess($user, Notification $n): bool
    {
        if ($user->isPatient()) {
            $patient = Patient::where('user_id', $user->id)->first();
            return $n->audience === 'patient'
                && $n->channel === 'patient_mobile'
                && $patient
                && (int) $n->patient_id === (int) $patient->id;
        }

        if ($n->recipient_user_id && (int) $n->recipient_user_id === (int) $user->id) {
            return true;
        }

        return $n->channel === 'staff_web' && $n->audience === $this->audienceForUser($user);
    }
}

