<?php

namespace Database\Seeders;

use App\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Hash;

class ClinovaDefaultUsersSeeder extends Seeder
{
    public function run(): void
    {
        $password = env('CLINOVA_DEFAULT_PASSWORD', 'Clinova@123456');

        $defs = [
            ['role' => 'Admin', 'username' => 'admin', 'email' => 'admin@local.test', 'name' => 'Admin'],
            ['role' => 'Doctor', 'username' => 'doctor', 'email' => 'doctor@local.test', 'name' => 'Doctor'],
            ['role' => 'Nurse', 'username' => 'nurse', 'email' => 'nurse@local.test', 'name' => 'Nurse'],
            ['role' => 'Secretary', 'username' => 'secretary', 'email' => 'secretary@local.test', 'name' => 'Secretary'],
            ['role' => 'Patient', 'username' => 'patient', 'email' => 'patient@local.test', 'name' => 'Patient'],
        ];

        foreach ($defs as $d) {
            $u = User::firstOrCreate(
                ['username' => $d['username']],
                [
                    'name' => $d['name'],
                    'email' => $d['email'],
                    'password' => Hash::make($password),
                    'role' => $d['role'],
                ]
            );

            // Mettre à jour les infos non sensibles, sans toucher au mot de passe (surtout admin verrouillé).
            $u->forceFill([
                'name' => $d['name'],
                'email' => $d['email'],
                'role' => $d['role'],
            ])->save();
        }
    }
}

