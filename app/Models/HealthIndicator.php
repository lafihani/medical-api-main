<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class HealthIndicator extends Model
{
    use HasFactory;

    protected $fillable = [
        'patient_id',
        'pain_level',
        'temperature',
        'dressing_status',
        'recorded_at',
        'image_path',
    ];

    protected $casts = [
        'recorded_at' => 'datetime',
    ];

    protected $appends = ['image_url'];

    /**
     * URL publique de la photo de suivi pansement (pour Dashboard et app mobile).
     */
    public function getImageUrlAttribute(): ?string
    {
        if (!$this->image_path) {
            return null;
        }
        return \Illuminate\Support\Facades\Storage::disk('public')->url($this->image_path);
    }

    /**
     * Get the patient for this health indicator.
     */
    public function patient(): BelongsTo
    {
        return $this->belongsTo(Patient::class);
    }

    /**
     * Check if this indicator triggers an alert
     */
    public function shouldTriggerAlert(): bool
    {
        // Pain level > 7
        if ($this->pain_level > 7) {
            return true;
        }

        // Temperature > 38°C (alerte rouge immédiate) ou < 36°C
        if ($this->temperature > 38 || $this->temperature < 36.0) {
            return true;
        }

        // Dressing status infected
        if ($this->dressing_status === 'Infected') {
            return true;
        }

        return false;
    }

    /**
     * Get alert message if applicable
     */
    public function getAlertMessage(): ?string
    {
        if ($this->pain_level > 7) {
            return "High pain level detected: {$this->pain_level}/10";
        }

        if ($this->temperature > 38) {
            return "Température élevée : {$this->temperature}°C (alerte immédiate)";
        }

        if ($this->temperature < 36.0) {
            return "Low temperature detected: {$this->temperature}°C";
        }

        if ($this->dressing_status === 'Infected') {
            return "Dressing infection detected";
        }

        return null;
    }
}
