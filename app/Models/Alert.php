<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Alert extends Model
{
    use HasFactory;

    protected $fillable = [
        'patient_id',
        'assigned_doctor_id',
        'indicator_type',
        'value',
        'priority',
        'message',
        'status',
        'acknowledged_at',
        'assigned_at',
        'escalated_at',
        'reassigned_count',
    ];

    protected $casts = [
        'acknowledged_at' => 'datetime',
        'assigned_at' => 'datetime',
        'escalated_at' => 'datetime',
    ];

    /**
     * Get the patient for this alert.
     */
    public function patient(): BelongsTo
    {
        return $this->belongsTo(Patient::class);
    }

    public function assignedDoctor(): BelongsTo
    {
        return $this->belongsTo(User::class, 'assigned_doctor_id');
    }

    /**
     * Mark alert as acknowledged
     */
    public function acknowledge(): void
    {
        $this->update(['status' => 'acknowledged', 'acknowledged_at' => now()]);
    }

    /**
     * Check if alert is new
     */
    public function isNew(): bool
    {
        return $this->status === 'new';
    }

    /**
     * Check if alert is acknowledged
     */
    public function isAcknowledged(): bool
    {
        return $this->status === 'acknowledged';
    }
}
