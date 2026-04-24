<?php

namespace Tests\Feature;

use App\Models\Patient;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class PatientApiTest extends TestCase
{
    use RefreshDatabase;

    /** @test */
    public function patients_index_requires_authentication(): void
    {
        $response = $this->getJson('/api/patients');
        $response->assertStatus(401);
    }

    /** @test */
    public function doctor_can_list_patients(): void
    {
        $doctor = User::factory()->create(['role' => 'Doctor']);
        $token = \Tymon\JWTAuth\Facades\JWTAuth::fromUser($doctor);

        $user = User::factory()->create(['role' => 'Patient']);
        Patient::create([
            'user_id' => $user->id,
            'age' => 30,
            'gender' => 'Male',
            'medical_history' => 'None',
        ]);

        $response = $this->getJson('/api/patients', [
            'Authorization' => 'Bearer ' . $token,
        ]);

        $response->assertStatus(200)
            ->assertJsonPath('success', true)
            ->assertJsonStructure(['data']);
    }

    /** @test */
    public function can_show_patient_when_authorized(): void
    {
        $doctor = User::factory()->create(['role' => 'Doctor']);
        $token = \Tymon\JWTAuth\Facades\JWTAuth::fromUser($doctor);

        $user = User::factory()->create(['role' => 'Patient']);
        $patient = Patient::create([
            'user_id' => $user->id,
            'age' => 30,
            'gender' => 'Male',
            'medical_history' => 'None',
        ]);

        $response = $this->getJson('/api/patients/' . $patient->id, [
            'Authorization' => 'Bearer ' . $token,
        ]);

        $response->assertStatus(200)
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.id', $patient->id);
    }

    /** @test */
    public function patient_show_returns_404_for_missing_id(): void
    {
        $user = User::factory()->create(['role' => 'Doctor']);
        $token = \Tymon\JWTAuth\Facades\JWTAuth::fromUser($user);

        $response = $this->getJson('/api/patients/99999', [
            'Authorization' => 'Bearer ' . $token,
        ]);

        $response->assertStatus(404);
    }
}
