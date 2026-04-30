<?php

namespace Tests\Feature;

use App\Mail\PatientAdmissionCredentialsMail;
use App\Models\Patient;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Mail;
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
            'assigned_doctor_id' => $doctor->id,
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

    /** @test */
    public function secretary_can_create_patient_with_auto_generated_credentials_and_chamber_number(): void
    {
        Mail::fake();

        $secretary = User::factory()->create(['role' => 'Secretary']);
        $token = \Tymon\JWTAuth\Facades\JWTAuth::fromUser($secretary);

        $payload = [
            'age' => 25,
            'gender' => 'Male',
            'phone' => '0612345678',
            'address' => 'Rue Exemple',
            'new_user' => [
                'name' => 'Patient Test',
                'email' => 'patient.test@example.com',
                // username/password intentionally omitted to trigger auto-generation
            ],
        ];

        $response = $this->postJson('/api/patients', $payload, [
            'Authorization' => 'Bearer ' . $token,
        ]);

        $response->assertStatus(201)
            ->assertJsonPath('success', true)
            ->assertJsonPath('message', 'Patient created successfully')
            ->assertJsonStructure(['data' => ['id', 'user', 'chamber_number']]);

        $patientId = (int) $response->json('data.id');
        $patient = Patient::with('user')->findOrFail($patientId);

        $this->assertNotNull($patient->user);
        $this->assertNotEmpty($patient->user->username);
        $this->assertNotEmpty($patient->chamber_number);
        $this->assertStringStartsWith('CH-', (string) $patient->chamber_number);

        Mail::assertSent(PatientAdmissionCredentialsMail::class, function (PatientAdmissionCredentialsMail $mail) use ($patient) {
            return $mail->user->id === $patient->user->id
                && $mail->chamberNumber === (string) $patient->chamber_number;
        });
    }

    /** @test */
    public function secretary_can_list_all_patients_but_does_not_receive_sensitive_fields(): void
    {
        $secretary = User::factory()->create(['role' => 'Secretary']);
        $token = \Tymon\JWTAuth\Facades\JWTAuth::fromUser($secretary);

        $u1 = User::factory()->create(['role' => 'Patient']);
        $p1 = Patient::create([
            'user_id' => $u1->id,
            'age' => 30,
            'gender' => 'Male',
            'first_name' => 'A',
            'last_name' => 'B',
            'diagnosis' => 'Sensitive diagnosis',
            'doctor_observations' => 'Sensitive obs',
        ]);

        $u2 = User::factory()->create(['role' => 'Patient']);
        $p2 = Patient::create([
            'user_id' => $u2->id,
            'age' => 40,
            'gender' => 'Female',
            'first_name' => 'C',
            'last_name' => 'D',
        ]);

        $response = $this->getJson('/api/patients', [
            'Authorization' => 'Bearer ' . $token,
        ]);

        $response->assertStatus(200)
            ->assertJsonPath('success', true);

        $ids = array_map(fn ($row) => $row['id'] ?? null, $response->json('data') ?? []);
        $this->assertContains($p1->id, $ids);
        $this->assertContains($p2->id, $ids);

        $first = collect($response->json('data'))->firstWhere('id', $p1->id);
        $this->assertIsArray($first);
        $this->assertArrayNotHasKey('diagnosis', $first);
        $this->assertArrayNotHasKey('doctor_observations', $first);
        $this->assertArrayNotHasKey('medical_history', $first);
    }
}
