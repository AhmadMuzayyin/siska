<?php

namespace Database\Seeders;

use App\Enums\SemesterType;
use App\Enums\UserRole;
use App\Models\KategoriNilaiHarian;
use App\Models\Lembaga;
use App\Models\Semester;
use App\Models\Setting;
use App\Models\TahunAkademik;
use App\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Carbon;

class DatabaseSeeder extends Seeder
{
    /**
     * Seed the application's database.
     */
    public function run(): void
    {
        Setting::query()->firstOrCreate([], [
            'is_installed' => true,
            'is_multi_lembaga' => true,
            'installed_modules' => ['akademik', 'jadwal_absensi', 'nilai', 'spp', 'absensi_guru', 'gaji_guru', 'konten', 'lembagas'],
            'lembaga' => 'MDTA ARROQY',
            'nsm' => '121235000001',
            'alamat' => 'Jl. Bukit Ganji, Desa Gadu Barat, Kec. Ganding, Kab. Sumenep',
            'email' => 'arroqy@gmail.com',
            'telepon' => '6285179695497',
            'payroll_cutoff_day' => 25,
            'fitur_pesan_whatsapp' => true,
            'pesan_whatsapp' => 'Assalamu\'alaikum, ada yang bisa kami bantu mengenai MDTA ARROQY?',
            'google_maps_url' => 'https://www.google.com/maps/embed?pb=!1m18!1m12!1m3!1d3959.922616837216!2d113.6832844757407!3d-7.018382168753321!2m3!1f0!2f0!3f0!3m2!1i1024!2i768!4f13.1!3m3!1m2!1s0x2dd9dc6227720e73%3A0xa475564987ce7704!2sARROQY!5e0!3m2!1sid!2sid!4v1786813851495!5m2!1sid!2sid',
        ]);

        $admin = User::query()->firstOrCreate(
            ['email' => 'admin@admin.com'],
            [
                'name' => 'Administrator',
                'role' => UserRole::Admin,
                'password' => 'password',
                'email_verified_at' => now(),
            ]
        );

        $lembagaDefault = Lembaga::query()->firstOrCreate(['kode' => 'MDTA-01'], [
            'nama' => 'MDTA ARROQY',
            'is_active' => true,
        ]);

        $tahunMulai = now()->month >= 7 ? now()->year : now()->year - 1;

        $tahunAkademik = TahunAkademik::query()->firstOrCreate([
            'nama' => $tahunMulai.'/'.($tahunMulai + 1),
        ]);

        $semesterGanjil = Semester::query()->firstOrCreate(
            [
                'tahun_akademik_id' => $tahunAkademik->id,
                'tipe' => SemesterType::Ganjil,
            ],
            [
                'mulai' => Carbon::create($tahunMulai, 7, 1),
                'selesai' => Carbon::create($tahunMulai, 12, 31),
                'is_aktif' => false,
            ]
        );

        $semesterGenap = Semester::query()->firstOrCreate(
            [
                'tahun_akademik_id' => $tahunAkademik->id,
                'tipe' => SemesterType::Genap,
            ],
            [
                'mulai' => Carbon::create($tahunMulai + 1, 1, 1),
                'selesai' => Carbon::create($tahunMulai + 1, 6, 30),
                'is_aktif' => true,
            ]
        );

        // Seed default Dynamic Daily Grade Categories for SAW
        KategoriNilaiHarian::query()->firstOrCreate(['kode' => 'KNH-001'], [
            'lembaga_id' => $lembagaDefault->id,
            'nama' => 'Sikap & Akhlaq',
            'bobot' => 25,
            'is_wajib' => true,
            'keterangan' => 'Penilaian akhlaq mulia dan adab berguru',
        ]);

        KategoriNilaiHarian::query()->firstOrCreate(['kode' => 'KNH-002'], [
            'lembaga_id' => $lembagaDefault->id,
            'nama' => 'Kesopanan & Kehadiran',
            'bobot' => 25,
            'is_wajib' => true,
            'keterangan' => 'Kedisiplinan serta kelakuan harian santri',
        ]);

        KategoriNilaiHarian::query()->firstOrCreate(['kode' => 'KNH-003'], [
            'lembaga_id' => $lembagaDefault->id,
            'nama' => 'Capaian Hafalan & Munaqasyah',
            'bobot' => 25,
            'is_wajib' => true,
            'keterangan' => 'Target setoran juz & kelancaran munaqasyah',
        ]);

        KategoriNilaiHarian::query()->firstOrCreate(['kode' => 'KNH-004'], [
            'lembaga_id' => $lembagaDefault->id,
            'nama' => 'Kedisiplinan Shalat & Ibadah',
            'bobot' => 25,
            'is_wajib' => true,
            'keterangan' => 'Kehadiran shalat berjamaah & amalan ibadah',
        ]);

        // Seed Program Pendidikan
        $this->call(ProgramSeeder::class);

        // Execute RoleAndPermissionSeeder AFTER user records are created
        $this->call(RoleAndPermissionSeeder::class);
    }
}
