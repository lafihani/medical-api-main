<?php

namespace App\Http\Controllers;

use App\Models\DoctorAvailability;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;

class DoctorAvailabilityController extends Controller
{
    public function show()
    {
        $user = Auth::user();
        if (! $user || ! $user->isDoctor()) {
            return response()->json(['success' => false, 'message' => 'Unauthorized'], 403);
        }

        $row = DoctorAvailability::firstOrCreate(
            ['doctor_id' => $user->id],
            ['status' => 'available', 'last_seen_at' => now()]
        );

        $row->forceFill(['last_seen_at' => now()])->save();

        return response()->json(['success' => true, 'data' => $row]);
    }

    public function update(Request $request)
    {
        $user = Auth::user();
        if (! $user || ! $user->isDoctor()) {
            return response()->json(['success' => false, 'message' => 'Unauthorized'], 403);
        }

        $data = $request->validate([
            'status' => 'required|string|in:available,busy,offline,on_call',
        ]);

        $row = DoctorAvailability::firstOrCreate(
            ['doctor_id' => $user->id],
            ['status' => 'available', 'last_seen_at' => now()]
        );

        $row->forceFill([
            'status' => $data['status'],
            'last_seen_at' => now(),
        ])->save();

        return response()->json(['success' => true, 'data' => $row]);
    }
}

