const fs = require('fs');
const path = require('path');
const YAML = require('yaml');

const openApiSpec = {
  openapi: "3.0.3",
  info: {
    title: "Kedota Physiotherapy App - API Documentation & Swagger",
    version: "2.0.0",
    description: `Dokumentasi API lengkap untuk aplikasi **Kedota Physiotherapy (v2.0.0+2)**, mencakup seluruh Screen/Halaman aplikasi (Splash, Onboarding, Sign In, Sign Up, Verifikasi OTP & PIN, Home Dashboard, Alur Reservasi Layanan, Detail & Riwayat Janji Temu, Reschedule Jadwal, Pelunasan Pembayaran, Membership VIP, Reward & Voucher, Riwayat Poin, Kedota Asisten Virtual AI Chatbot, Edit Profil, Ubah Kontak & PIN, hingga Logging Error).

### Staged Release & Feature Toggle Architecture (\`AppFeatureFlags\`)
- **v2.0.0+2 (Active Default)**: \`ENABLE_MEMBERSHIP=true\` dan \`ENABLE_REWARD=true\` (Bottom Navigation 5 tab: Home, History, Membership, Reward, Profile + promo & voucher checkout).
- **v1.0.0+1 (Staged Release 1)**: \`--dart-define=ENABLE_MEMBERSHIP=false --dart-define=ENABLE_REWARD=false\` menyembunyikan modul Membership & Reward (Bottom Navigation 3 tab: Home, History, Profile).

### Keamanan Transport & RLS Hardening
- **Enkripsi Payload**: Endpoint \`/functions/v1/update-pin\` dan \`/functions/v1/ai-chat\` memakai **AES-256-CBC + HMAC-SHA256** (\`X-Encrypted: 1\`, \`X-Encryption: AES-256-CBC\`, envelope \`{ data, iv, sig }\`) pada request dan response \`2xx\` melalui \`RestCryptoInterceptor\`.
- **RLS Privacy Hardening**: \`public.profiles\` dan \`public.appointments\` membatasi \`SELECT\` langsung ke \`authenticated\` owner (\`auth.uid()\`). Cek pendaftaran akun pra-login, verifikasi tanggal lahir/PIN, Google linking, dan ketersediaan slot jadwal dijalankan lewat \`SECURITY DEFINER\` RPCs tanpa mengekspos PII. Tabel \`public.otp_codes\` hanya dapat diakses oleh \`service_role\` (nol akses REST \`anon\`/\`authenticated\`), sedangkan \`public.payment_transactions\` membatasi \`SELECT\` ke \`auth.uid() = user_id\`.

Dokumentasi ini mencakup:
- Seluruh metode HTTP: **GET, POST, PATCH, PUT, DELETE**.
- Seluruh 12 tabel database Supabase beserta kolom & relasinya:
  - \`profiles\` (21 kolom)
  - \`appointments\` (39 kolom)
  - \`error_logs\` (8 kolom)
  - \`membership_plans\` (9 kolom)
  - \`user_memberships\` (11 kolom)
  - \`reward_vouchers\` (15 kolom)
  - \`user_vouchers\` (11 kolom)
  - \`reward_point_events\` (7 kolom)
  - \`chat_conversations\` (6 kolom)
  - \`chat_messages\` (9 kolom)
  - \`otp_codes\` (10 kolom, internal \`service_role\` only)
  - \`payment_transactions\` (20 kolom)
  - \`storage.objects\` (\`profile-photos\` bucket)
- Stored Procedures (RPC PostgreSQL): Appointment Lifecycle (\`expire_overdue_appointments\`, \`reschedule_appointment\`, \`settle_appointment_payment\`), RLS Auth/Privacy & Slot Checks (9 RPCs), Reward/Voucher/Referral (6 RPCs), dan Membership VIP (3 RPCs termasuk \`activate_paid_membership\` internal \`service_role\`).
- Supabase Edge Functions (9 functions aktif): \`update-pin\`, \`ai-chat\`, \`client-error-log\`, \`delete-account\`, \`send-otp\` (WhatsApp primary + SMS fallback resmi), \`verify-otp\`, \`midtrans-create-transaction\`, \`midtrans-webhook\`, dan \`midtrans-status\`.
- Supabase Auth Service endpoints (OAuth Google/Apple, OTP Auth, Email/PIN Password).`
  },
  servers: [
    {
      url: "https://{projectRef}.supabase.co",
      description: "Supabase Cloud Production Server (konfigurasi SUPABASE_URL di .env)",
      variables: {
        projectRef: {
          default: "your-project-ref",
          description: "Supabase Project Reference ID"
        }
      }
    },
    {
      url: "http://localhost:54321",
      description: "Supabase Local Development Server"
    }
  ],
  tags: [
    {
      name: "Screen: Splash & App Init",
      description: "Pengecekan sesi login, token refresh, dan verifikasi kelengkapan profil pengguna saat aplikasi pertama kali dibuka."
    },
    {
      name: "Screen: Sign In",
      description: "Autentikasi pengguna melalui Nomor Telepon, Google Sign-In (OAuth/ID Token), dan Apple Sign-In."
    },
    {
      name: "Screen: OTP Verification",
      description: "Pengiriman dan verifikasi One-Time Password (OTP) 6-digit via SMS/WhatsApp atau Email."
    },
    {
      name: "Screen: PIN Verification & Forgot PIN",
      description: "Verifikasi 6-digit PIN transaksi/keamanan akun serta alur reset PIN lupa menggunakan validasi tanggal lahir dan OTP."
    },
    {
      name: "Screen: Profile Completion & Sign Up",
      description: "Pendaftaran akun baru dan pengisian biodata (nama, NIK, tanggal lahir, jenis kelamin, alamat, foto profil, dan generasi kode rekam medis KDT)."
    },
    {
      name: "Screen: Home & Dashboard",
      description: "Halaman utama: ringkasan profil pasien, kartu janji temu terdekat (upcoming), progress rehabilitasi, aktivitas harian, dan otomatisasi expired janji temu."
    },
    {
      name: "Screen: Reservation Flow",
      description: "Alur pemesanan jadwal fisioterapi (Klinik atau Home Care), pemilihan tanggal, pengecekan ketersediaan slot bebas bentrok, paket sesi, referral, voucher, dan pembayaran."
    },
    {
      name: "Screen: History & Appointment List",
      description: "Daftar riwayat reservasi janji temu dengan filter tab (Mendatang / Upcoming, Selesai / Completed, Batas Waktu / Expired, Dibatalkan / Cancelled)."
    },
    {
      name: "Screen: Appointment Detail",
      description: "Detail lengkap janji temu, rekam medis klinis (skor nyeri VAS, ROM, MMT, ODI), SIPF terapis, pembatalan janji temu, dan invoice."
    },
    {
      name: "Screen: Reschedule Appointment",
      description: "Fitur pemindahan jadwal janji temu dengan validasi slot waktu tersedia dan penegakan batas waktu reschedule (kebijakan H-24 jam)."
    },
    {
      name: "Screen: Settle Payment",
      description: "Pelunasan sisa pembayaran bagi reservasi dengan sistem DP (Deposit Plan)."
    },
    {
      name: "Screen: Membership VIP",
      description: "Paket Kedota Care VIP Membership (60 hari, benefit voucher bulanan, tracking penghematan bulanan, dan checkout aktivasi)."
    },
    {
      name: "Screen: Reward & Voucher",
      description: "Program poin loyalitas Kedota Reward, tier level pasien, klaim daily task, penukaran voucher katalog (termasuk VIP-exclusive), dan manajemen Voucher Saya."
    },
    {
      name: "Screen: Point History",
      description: "Riwayat ledger transaksi masuk/keluar poin reward pasien dari bonus selamat datang, sesi selesai, aktivitas harian, hingga penukaran voucher."
    },
    {
      name: "Screen: AI Virtual Assistant",
      description: "Layanan Kedota Asisten Virtual terenkripsi end-to-server untuk konsultasi singkat, info jadwal pasien, handover CS WhatsApp, dan deep-link booking."
    },
    {
      name: "Screen: Notifications",
      description: "Pusat notifikasi status jadwal, peringatan jatuh tempo, dan preferensi pemberitahuan pengguna."
    },
    {
      name: "Screen: Settings & Profile",
      description: "Ringkasan profil akun, pengaturan privasi, ganti bahasa, logout, serta penghapusan akun."
    },
    {
      name: "Screen: Edit Profile",
      description: "Pembaruan informasi profil pengguna dan upload/pergantian avatar foto profil."
    },
    {
      name: "Screen: Change Contact",
      description: "Pergantian nomor telepon atau email terdaftar disertai verifikasi OTP keamanan."
    },
    {
      name: "Screen: Change PIN",
      description: "Pembaruan 6-digit PIN keamanan melalui Edge Function terenkripsi AES-256-CBC + HMAC-SHA256."
    },
    {
      name: "Auth & RLS Privacy RPCs",
      description: "SECURITY DEFINER PostgreSQL RPCs untuk cek ketersediaan akun/slot jadwal tanpa membuka akses SELECT tabel sensitif ke anon."
    },
    {
      name: "Storage: Profile Photos",
      description: "Supabase Storage API untuk upload, unduh, dan hapus foto profil pengguna."
    },
    {
      name: "System: Edge Functions & Logging",
      description: "Edge Functions terenkripsi (AES-256-CBC + HMAC-SHA256), OTP server-side (WhatsApp/SMS), penghapusan akun mandiri, dan logging error 5xx dari aplikasi Flutter."
    },
    {
      name: "Payment Gateway: Midtrans",
      description: "Integrasi Midtrans Core API (QRIS, GoPay, ShopeePay, Virtual Account Bank) & Snap (OVO, Kartu), verifikasi webhook SHA-512, polling status transaksi, dan pencatatan `payment_transactions`."
    }
  ],
  paths: {
    // -------------------------------------------------------------------------
    // AUTH ENDPOINTS
    // -------------------------------------------------------------------------
    "/auth/v1/token": {
      post: {
        tags: ["Screen: Sign In", "Screen: PIN Verification & Forgot PIN", "Screen: Splash & App Init"],
        summary: "Auth Token (Password, Google/Apple ID Token, atau Refresh Token)",
        description: `Endpoint utama autentikasi Supabase Auth.
Mendukung 3 metode \`grant_type\` melalui query parameter:
- \`password\`: Sign In dengan email (atau \`{phone}@kedota.local\`) dan PIN 6-digit.
- \`id_token\`: Sign In via Google Sign-In SDK atau Apple Sign-In.
- \`refresh_token\`: Memperbarui token sesi pengguna yang telah kedaluwarsa.`,
        parameters: [
          {
            name: "grant_type",
            in: "query",
            required: true,
            description: "Tipe otentikasi yang diminta",
            schema: {
              type: "string",
              enum: ["password", "id_token", "refresh_token"],
              example: "password"
            }
          }
        ],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: {
                oneOf: [
                  { $ref: "#/components/schemas/AuthPasswordLoginRequest" },
                  { $ref: "#/components/schemas/AuthIdTokenLoginRequest" },
                  { $ref: "#/components/schemas/AuthRefreshTokenRequest" }
                ]
              }
            }
          }
        },
        responses: {
          "200": {
            description: "Login berhasil, mengembalikan token sesi pengguna.",
            content: {
              "application/json": {
                schema: {
                  $ref: "#/components/schemas/AuthSessionResponse"
                }
              }
            }
          },
          "400": {
            description: "Kredensial tidak valid, PIN salah, atau token kedaluwarsa.",
            content: {
              "application/json": {
                schema: {
                  $ref: "#/components/schemas/ErrorResponse"
                }
              }
            }
          }
        }
      }
    },
    "/auth/v1/signup": {
      post: {
        tags: ["Screen: Profile Completion & Sign Up"],
        summary: "Daftar Akun Baru (Sign Up)",
        description: "Mendaftarkan identitas akun baru ke Supabase Auth dengan email/phone, password PIN, dan user metadata.",
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: {
                $ref: "#/components/schemas/AuthSignUpRequest"
              }
            }
          }
        },
        responses: {
          "200": {
            description: "Pendaftaran user auth berhasil.",
            content: {
              "application/json": {
                schema: {
                  $ref: "#/components/schemas/AuthSessionResponse"
                }
              }
            }
          },
          "422": {
            description: "Email atau nomor telepon sudah terdaftar.",
            content: {
              "application/json": {
                schema: {
                  $ref: "#/components/schemas/ErrorResponse"
                }
              }
            }
          }
        }
      }
    },
    "/auth/v1/otp": {
      post: {
        tags: ["Screen: OTP Verification", "Screen: PIN Verification & Forgot PIN", "Screen: Change Contact"],
        summary: "Kirim Kode OTP (SMS / WhatsApp / Email)",
        description: "Mengirimkan 6-digit kode One-Time Password ke nomor telepon atau email pengguna untuk verifikasi login, lupa PIN, atau ganti kontak.",
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: {
                $ref: "#/components/schemas/SendOtpRequest"
              }
            }
          }
        },
        responses: {
          "200": {
            description: "Kode OTP berhasil dikirim.",
            content: {
              "application/json": {
                schema: {
                  type: "object",
                  properties: {
                    message: { type: "string", example: "OTP sent successfully" }
                  }
                }
              }
            }
          },
          "429": {
            description: "Rate limit: terlalu banyak permintaan OTP dalam waktu singkat.",
            content: {
              "application/json": {
                schema: {
                  $ref: "#/components/schemas/ErrorResponse"
                }
              }
            }
          }
        }
      }
    },
    "/auth/v1/verify": {
      post: {
        tags: ["Screen: OTP Verification", "Screen: Change Contact"],
        summary: "Verifikasi Kode OTP",
        description: "Memvalidasi kode 6 digit OTP yang dimasukkan pengguna pada screen verifikasi.",
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: {
                $ref: "#/components/schemas/VerifyOtpRequest"
              }
            }
          }
        },
        responses: {
          "200": {
            description: "Verifikasi OTP sukses.",
            content: {
              "application/json": {
                schema: {
                  $ref: "#/components/schemas/AuthSessionResponse"
                }
              }
            }
          },
          "400": {
            description: "Kode OTP salah atau telah kedaluwarsa.",
            content: {
              "application/json": {
                schema: {
                  $ref: "#/components/schemas/ErrorResponse"
                }
              }
            }
          }
        }
      }
    },
    "/auth/v1/user": {
      get: {
        tags: ["Screen: Splash & App Init", "Screen: Settings & Profile"],
        summary: "Get Current Auth User",
        description: "Mengambil data identitas pengguna yang sedang terautentikasi berdasarkan Bearer Access Token.",
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        responses: {
          "200": {
            description: "Data user auth aktif.",
            content: {
              "application/json": {
                schema: {
                  $ref: "#/components/schemas/AuthUser"
                }
              }
            }
          },
          "401": {
            description: "Unauthenticated / token expired."
          }
        }
      },
      put: {
        tags: ["Screen: Settings & Profile", "Screen: Change Contact"],
        summary: "Update Auth User Attributes",
        description: "Memperbarui atribut internal user auth seperti email akun atau password.",
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: {
                type: "object",
                properties: {
                  email: { type: "string", format: "email" },
                  password: { type: "string" },
                  data: { type: "object", description: "User metadata" }
                }
              }
            }
          }
        },
        responses: {
          "200": {
            description: "Data akun auth berhasil diperbarui.",
            content: {
              "application/json": {
                schema: {
                  $ref: "#/components/schemas/AuthUser"
                }
              }
            }
          }
        }
      }
    },
    "/auth/v1/logout": {
      post: {
        tags: ["Screen: Settings & Profile"],
        summary: "Logout / Keluar Sesi",
        description: "Membatalkan sesi token aktif pengguna dari server dan perangkat.",
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        responses: {
          "204": {
            description: "Berhasil keluar dari sesi."
          }
        }
      }
    },

    // -------------------------------------------------------------------------
    // REST API: PROFILES TABLE (CRUD)
    // -------------------------------------------------------------------------
    "/rest/v1/profiles": {
      get: {
        tags: ["Screen: Splash & App Init", "Screen: Sign In", "Screen: Home & Dashboard", "Screen: Settings & Profile", "Screen: Edit Profile"],
        summary: "GET Profiles (Ambil Data Profil Milik Sendiri via Owner RLS)",
        description: `Mengambil data baris dari tabel \`public.profiles\` dengan kebijakan RLS \`profiles_select_own\` (\`id = auth.uid()\`, khusus \`authenticated\`).
Akses \`anon\` dicabut untuk melindungi PII pasien; pengecekan pra-login menggunakan RPCs (\`check_phone_account_status\`, \`is_email_registered\`, \`is_medical_code_available\`, \`resolve_login_auth_email\`).
Digunakan pada:
- **Splash Screen**: Verifikasi profil user aktif (\`id=eq.{userId}\`) dan mengecek status \`is_profile_complete\`.
- **Home & Dashboard**: Mengambil nama pasien, URL avatar, dan kode rekam medis (\`medical_code\`).
- **Edit Profile**: Mengambil seluruh detail kolom profil milik sendiri untuk ditampilkan di form edit.`,
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        parameters: [
          {
            name: "id",
            in: "query",
            description: "Filter ID pengguna (UUID auth)",
            schema: { type: "string", example: "eq.550e8400-e29b-41d4-a716-446655440000" }
          },
          {
            name: "phone",
            in: "query",
            description: "Filter nomor telepon terdaftar",
            schema: { type: "string", example: "eq.+6281234567890" }
          },
          {
            name: "email",
            in: "query",
            description: "Filter email kontak",
            schema: { type: "string", example: "eq.budi@example.com" }
          },
          {
            name: "select",
            in: "query",
            description: "Kolom-kolom yang ingin diambil (PostgREST syntax)",
            schema: { type: "string", default: "*" }
          }
        ],
        responses: {
          "200": {
            description: "Daftar profil yang cocok.",
            content: {
              "application/json": {
                schema: {
                  type: "array",
                  items: {
                    $ref: "#/components/schemas/Profile"
                  }
                }
              }
            }
          }
        }
      },
      post: {
        tags: ["Screen: Profile Completion & Sign Up"],
        summary: "POST Profiles (Insert Profil Baru)",
        description: `Membuat record baris profil baru pada tabel \`public.profiles\` saat pengguna menyelesaikan registrasi akun.
Menyimpan seluruh data biodata pasien termasuk hash PIN dan kode rekam medis unik.`,
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        parameters: [
          {
            name: "Prefer",
            in: "header",
            description: "Preferensi PostgREST untuk mengembalikan data hasil insert",
            schema: { type: "string", example: "return=representation" }
          }
        ],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: {
                $ref: "#/components/schemas/ProfileInsertRequest"
              }
            }
          }
        },
        responses: {
          "201": {
            description: "Profil berhasil dibuat.",
            content: {
              "application/json": {
                schema: {
                  type: "array",
                  items: {
                    $ref: "#/components/schemas/Profile"
                  }
                }
              }
            }
          },
          "409": {
            description: "Duplikasi data unik (misalnya medical_code atau ID sudah ada)."
          }
        }
      },
      patch: {
        tags: ["Screen: Edit Profile", "Screen: Change Contact", "Screen: PIN Verification & Forgot PIN"],
        summary: "PATCH Profiles (Update Kolom Profil Pengguna)",
        description: `Memperbarui sebagian kolom pada baris profil pengguna di tabel \`public.profiles\`.
Digunakan untuk:
- Mengubah Nama, Tanggal Lahir, Jenis Kelamin, NIK, Alamat, atau URL Foto Profil.
- Memperbarui Nomor Telepon (\`phone\` & \`phone_changed_at\`).
- Memperbarui Email Kontak dan status \`email_verified\`.
- Memperbarui timestamp login terakhir (\`last_login_at\`).`,
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        parameters: [
          {
            name: "id",
            in: "query",
            required: true,
            description: "Filter ID baris pengguna yang diupdate (e.g. `eq.{userId}`)",
            schema: { type: "string", example: "eq.550e8400-e29b-41d4-a716-446655440000" }
          },
          {
            name: "Prefer",
            in: "header",
            description: "Preferensi PostgREST untuk mengembalikan data yang diperbarui",
            schema: { type: "string", example: "return=representation" }
          }
        ],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: {
                $ref: "#/components/schemas/ProfileUpdateRequest"
              }
            }
          }
        },
        responses: {
          "200": {
            description: "Profil berhasil diperbarui.",
            content: {
              "application/json": {
                schema: {
                  type: "array",
                  items: {
                    $ref: "#/components/schemas/Profile"
                  }
                }
              }
            }
          }
        }
      },
      delete: {
        tags: ["Screen: Settings & Profile"],
        summary: "DELETE Profiles (Deaktivasi / Hapus Akun)",
        description: `Menghapus atau menonaktifkan akun profil pengguna dari database (\`public.profiles\`). Biasanya dipicu dari opsi Hapus Akun pada Settings.`,
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        parameters: [
          {
            name: "id",
            in: "query",
            required: true,
            description: "Filter ID pengguna yang akan dihapus",
            schema: { type: "string", example: "eq.550e8400-e29b-41d4-a716-446655440000" }
          }
        ],
        responses: {
          "204": {
            description: "Profil berhasil dihapus."
          }
        }
      }
    },

    // -------------------------------------------------------------------------
    // REST API: APPOINTMENTS TABLE (CRUD)
    // -------------------------------------------------------------------------
    "/rest/v1/appointments": {
      get: {
        tags: [
          "Screen: Home & Dashboard",
          "Screen: History & Appointment List",
          "Screen: Appointment Detail",
          "Screen: Reservation Flow",
          "Screen: Notifications"
        ],
        summary: "GET Appointments (List / Filter / Detail Milik Sendiri via Owner RLS)",
        description: `Mengambil data dari tabel \`public.appointments\` yang dibatasi oleh kebijakan RLS \`appointments_select_own\` (\`booker_id = auth.uid()\`, khusus \`authenticated\`).
Catatan privasi: Pengecekan ketersediaan slot jadwal antar pasien tidak lagi mengkueri tabel ini langsung — gunakan RPC \`/rest/v1/rpc/get_booked_appointment_times\` atau \`/rest/v1/rpc/is_appointment_time_available\`.
Mendukung query parameter PostgREST:
- **Home Dashboard (Upcoming)**: \`booker_id=eq.{userId}&appointment_status=eq.upcoming&order=appointment_date.asc,appointment_time.asc&limit=1\`
- **Riwayat Lengkap**: \`booker_id=eq.{userId}&order=appointment_date.desc,appointment_time.desc\`
- **Filter Tab Status**: \`booker_id=eq.{userId}&appointment_status=eq.{status}\`
- **Detail Janji Temu**: \`id=eq.{appointmentId}\``,
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        parameters: [
          {
            name: "id",
            in: "query",
            description: "Filter berdasarkan ID Appointment",
            schema: { type: "string", example: "eq.8f1e582e-64d5-455b-9d41-789a12bc34de" }
          },
          {
            name: "booker_id",
            in: "query",
            description: "Filter berdasarkan ID pemesan (auth.uid)",
            schema: { type: "string", example: "eq.550e8400-e29b-41d4-a716-446655440000" }
          },
          {
            name: "appointment_status",
            in: "query",
            description: "Filter status appointment: upcoming, completed, expired, cancelled (mendukung neq.cancelled)",
            schema: { type: "string", example: "eq.upcoming" }
          },
          {
            name: "appointment_date",
            in: "query",
            description: "Filter tanggal janji temu (YYYY-MM-DD)",
            schema: { type: "string", example: "eq.2026-10-25" }
          },
          {
            name: "appointment_time",
            in: "query",
            description: "Filter jam janji temu (HH:MM:SS)",
            schema: { type: "string", example: "eq.10:00:00" }
          },
          {
            name: "service_type",
            in: "query",
            description: "Filter jenis layanan (Klinik atau Home Care)",
            schema: { type: "string", example: "eq.Klinik" }
          },
          {
            name: "clinic_name",
            in: "query",
            description: "Filter cabang klinik",
            schema: { type: "string", example: "eq.Klinik Kedota Malang Tunggulwulung" }
          },
          {
            name: "order",
            in: "query",
            description: "Urutan sorting data (e.g. `appointment_date.desc`)",
            schema: { type: "string", example: "appointment_date.desc,appointment_time.desc" }
          },
          {
            name: "limit",
            in: "query",
            description: "Batasan jumlah baris yang diambil",
            schema: { type: "integer", example: 1 }
          },
          {
            name: "select",
            in: "query",
            description: "Daftar kolom yang ingin diambil",
            schema: { type: "string", default: "*" }
          }
        ],
        responses: {
          "200": {
            description: "Daftar record appointment.",
            content: {
              "application/json": {
                schema: {
                  type: "array",
                  items: {
                    $ref: "#/components/schemas/Appointment"
                  }
                }
              }
            }
          }
        }
      },
      post: {
        tags: ["Screen: Reservation Flow"],
        summary: "POST Appointments (Buat Reservasi Baru)",
        description: `Membuat data reservasi janji temu baru pada tabel \`public.appointments\`.
Menyimpan informasi lengkap pasien, jenis layanan (Klinik/Home Care), jadwal tanggal & waktu, paket sesi, preferensi terapis, rincian biaya (base price, travel fee, diskon), dan metode pembayaran.
Trigger database \`prevent_appointment_slot_conflict\` akan secara otomatis memverifikasi dan mencegah slot waktu ganda yang bentrok.`,
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        parameters: [
          {
            name: "Prefer",
            in: "header",
            description: "Kembalikan representasi record yang di-insert",
            schema: { type: "string", example: "return=representation" }
          }
        ],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: {
                $ref: "#/components/schemas/AppointmentInsertRequest"
              }
            }
          }
        },
        responses: {
          "201": {
            description: "Reservasi janji temu berhasil dibuat.",
            content: {
              "application/json": {
                schema: {
                  type: "array",
                  items: {
                    $ref: "#/components/schemas/Appointment"
                  }
                }
              }
            }
          },
          "409": {
            description: "Slot waktu dan tanggal yang dipilih sudah terisi oleh pasien lain (conflict).",
            content: {
              "application/json": {
                schema: {
                  $ref: "#/components/schemas/ErrorResponse"
                }
              }
            }
          }
        }
      },
      patch: {
        tags: ["Screen: Appointment Detail", "Screen: Reservation Flow"],
        summary: "PATCH Appointments (Update / Batalkan Janji Temu)",
        description: `Memperbarui sebagian data janji temu.
Digunakan untuk:
- **Batalkan Janji Temu**: Mengubah \`appointment_status\` menjadi \`cancelled\`.
- **Backfill / Persist Booking Code**: Mengisi kolom \`booking_code\` dengan kode EMR canonical.
- **Update Evaluasi Klinis**: Memasukkan skor evaluasi medis pasca-terapi (\`clinical_note\`, \`vas_score\`, \`rom_score\`, \`mmt_score\`, \`odi_score\`, \`therapist_recommendation\`).`,
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        parameters: [
          {
            name: "id",
            in: "query",
            required: true,
            description: "Filter ID appointment yang diupdate",
            schema: { type: "string", example: "eq.8f1e582e-64d5-455b-9d41-789a12bc34de" }
          },
          {
            name: "Prefer",
            in: "header",
            schema: { type: "string", example: "return=representation" }
          }
        ],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: {
                $ref: "#/components/schemas/AppointmentUpdateRequest"
              }
            }
          }
        },
        responses: {
          "200": {
            description: "Data appointment berhasil diubah.",
            content: {
              "application/json": {
                schema: {
                  type: "array",
                  items: {
                    $ref: "#/components/schemas/Appointment"
                  }
                }
              }
            }
          }
        }
      },
      delete: {
        tags: ["Screen: Appointment Detail"],
        summary: "DELETE Appointments (Hapus Data Janji Temu)",
        description: "Menghapus record appointment dari database.",
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        parameters: [
          {
            name: "id",
            in: "query",
            required: true,
            description: "Filter ID appointment yang dihapus",
            schema: { type: "string", example: "eq.8f1e582e-64d5-455b-9d41-789a12bc34de" }
          }
        ],
        responses: {
          "204": {
            description: "Record appointment berhasil dihapus."
          }
        }
      }
    },

    // -------------------------------------------------------------------------
    // STORED PROCEDURES / RPC FUNCTIONS
    // -------------------------------------------------------------------------
    "/rest/v1/rpc/expire_overdue_appointments": {
      post: {
        tags: ["Screen: Home & Dashboard", "Screen: History & Appointment List"],
        summary: "RPC: Expire Overdue Appointments",
        description: `Memanggil fungsi database PostgreSQL \`public.expire_overdue_appointments()\`.
Mengecek semua janji temu berstatus \`upcoming\` milik user aktif yang jadwalnya telah lewat lebih dari 15 menit, lalu mengubah statusnya menjadi \`expired\`.
Mengembalikan daftar janji temu yang statusnya diperbarui.`,
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        requestBody: {
          required: false,
          content: {
            "application/json": {
              schema: {
                type: "object",
                properties: {}
              }
            }
          }
        },
        responses: {
          "200": {
            description: "Daftar appointment yang telah diubah statusnya menjadi expired.",
            content: {
              "application/json": {
                schema: {
                  type: "array",
                  items: {
                    $ref: "#/components/schemas/Appointment"
                  }
                }
              }
            }
          }
        }
      }
    },
    "/rest/v1/rpc/reschedule_appointment": {
      post: {
        tags: ["Screen: Reschedule Appointment"],
        summary: "RPC: Reschedule Appointment",
        description: `Memanggil stored procedure \`public.reschedule_appointment(p_appointment_id, p_appointment_date, p_appointment_time)\`.
Memindahkan jadwal janji temu dengan aturan bisnis:
1. Memverifikasi kepemilikan appointment (\`booker_id = auth.uid()\`).
2. Menegakkan jendela reschedule:
   - Jika belum bayar penuh / unexpired: minimal H-24 jam sebelum jadwal awal.
   - Jika sudah bayar (paid) & berstatus expired: diperbolehkan dalam rentang 24 jam setelah jadwal terlewat.
3. Memverifikasi bahwa slot baru tidak bertabrakan dengan pasien lain.
4. Memperbarui tanggal, jam, dan mengembalikan status ke \`upcoming\`.`,
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: {
                $ref: "#/components/schemas/RescheduleRpcRequest"
              }
            }
          }
        },
        responses: {
          "200": {
            description: "Janji temu berhasil dijadwalkan ulang.",
            content: {
              "application/json": {
                schema: {
                  $ref: "#/components/schemas/Appointment"
                }
              }
            }
          },
          "400": {
            description: "Jadwal berada di luar jendela yang diperbolehkan atau parameter tidak valid.",
            content: {
              "application/json": {
                schema: {
                  $ref: "#/components/schemas/ErrorResponse"
                }
              }
            }
          },
          "409": {
            description: "Slot tanggal & waktu baru bentrok dengan jadwal lain.",
            content: {
              "application/json": {
                schema: {
                  $ref: "#/components/schemas/ErrorResponse"
                }
              }
            }
          }
        }
      }
    },
    "/rest/v1/rpc/settle_appointment_payment": {
      post: {
        tags: ["Screen: Settle Payment", "Screen: Appointment Detail"],
        summary: "RPC: Settle Appointment Payment",
        description: `Memanggil stored procedure \`public.settle_appointment_payment(p_appointment_id, p_payment_method)\`.
Melunasi sisa tagihan janji temu berstatus \`pending\` (misalnya sisa pembayaran paket atau deposit):
- Mengubah \`payment_status\` menjadi \`paid\`.
- Mengatur metode pembayaran pelunasan \`payment_method\`.
- Mengatur sisa tagihan \`amount_due\` menjadi \`0\`.`,
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: {
                $ref: "#/components/schemas/SettlePaymentRpcRequest"
              }
            }
          }
        },
        responses: {
          "200": {
            description: "Pembayaran berhasil dilunasi.",
            content: {
              "application/json": {
                schema: {
                  $ref: "#/components/schemas/Appointment"
                }
              }
            }
          },
          "404": {
            description: "Appointment tidak ditemukan atau tidak memiliki sisa pembayaran berstatus pending."
          }
        }
      }
    },

    // -------------------------------------------------------------------------
    // EDGE FUNCTIONS
    // -------------------------------------------------------------------------
    "/functions/v1/update-pin": {
      post: {
        tags: ["Screen: Change PIN", "Screen: PIN Verification & Forgot PIN", "System: Edge Functions & Logging"],
        summary: "Edge Function: Update User Security PIN (Encrypted)",
        description: `Memperbarui 6-digit PIN keamanan pengguna dan menyinkronkan password Supabase Auth secara aman menggunakan payload terenkripsi **AES-256-CBC + HMAC-SHA256** (\`X-Encrypted: 1\`, \`X-Encryption: AES-256-CBC\`).
Mendukung 2 mode verifikasi:
1. **Authenticated Session**: Menyertakan JWT user aktif (\`user_id === resolved profile\`) untuk flow Ganti PIN.
2. **Forgot PIN (Session-less Recovery)**: Menyertakan \`phone\` dan \`birth_date\` (\`YYYY-MM-DD\`) yang diverifikasi di sisi server dengan anti-brute-force lockout \`429\`.

Payload JSON sebelum enkripsi (\`RestCryptoEnvelope\`):
\`{ profile_id?, phone?, new_pin_hash, new_pin, allow_same_pin?, birth_date? }\`.
Response \`200\` juga dikembalikan dalam format \`RestCryptoEnvelope\` terenkripsi (\`X-Encrypted: 1\`) yang berisi \`{ success: true, profile }\`.`,
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        parameters: [
          {
            name: "X-Encrypted",
            in: "header",
            required: true,
            description: "Flag penanda bahwa payload request & response terenkripsi RestCrypto",
            schema: { type: "string", example: "1" }
          },
          {
            name: "X-Encryption",
            in: "header",
            required: false,
            description: "Algoritma enkripsi payload",
            schema: { type: "string", example: "AES-256-CBC" }
          }
        ],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: {
                $ref: "#/components/schemas/RestCryptoEnvelope"
              }
            }
          }
        },
        responses: {
          "200": {
            description: "PIN berhasil diperbarui. Response body dibungkus RestCryptoEnvelope (header X-Encrypted: 1) berisi { success: true, profile }.",
            headers: {
              "X-Encrypted": {
                description: "Menandakan body response terenkripsi AES-256-CBC + HMAC-SHA256",
                schema: { type: "string", example: "1" }
              },
              "X-Encryption": {
                schema: { type: "string", example: "AES-256-CBC" }
              }
            },
            content: {
              "application/json": {
                schema: {
                  $ref: "#/components/schemas/RestCryptoEnvelope"
                }
              }
            }
          },
          "400": {
            description: "Format envelope/HMAC tidak valid, format PIN/hash salah, field wajib hilang, atau sameAsOldPin.",
            content: {
              "application/json": {
                schema: {
                  $ref: "#/components/schemas/EdgeFunctionErrorResponse"
                }
              }
            }
          },
          "401": {
            description: "Token tidak valid / tidak terautentikasi saat mode sesi aktif."
          },
          "403": {
            description: "Forbidden: mencoba mengubah PIN akun lain atau verifikasi tanggal lahir gagal."
          },
          "404": {
            description: "Profil target tidak ditemukan."
          },
          "429": {
            description: "Terlalu banyak percobaan gagal verifikasi tanggal lahir (rate limit / lockout dengan header Retry-After)."
          }
        }
      }
    },
    "/functions/v1/ai-chat": {
      post: {
        tags: ["Screen: AI Virtual Assistant", "System: Edge Functions & Logging"],
        summary: "Edge Function: Kedota Asisten Virtual (Encrypted AI Chat Gateway)",
        description: `Gateway chat AI **Kedota Asisten Virtual** yang terenkripsi **AES-256-CBC + HMAC-SHA256** (\`X-Encrypted: 1\`, \`X-Encryption: AES-256-CBC\`) pada request maupun response \`200\`.
Alur sisi server:
1. Validasi JWT user aktif non-anonymous dan status profil \`active\`.
2. Dekripsi payload \`{ conversation_id?, client_message_id, message (<=1000 chars), language ("id"|"en") }\`.
3. Cek idempotensi \`client_message_id\` dan rate limit (\`5 pesan/menit\`, \`100 pesan/hari\`).
4. Ambil konteks jadwal mendatang non-sensitif milik user via RLS, teruskan ke webhook AI eksternal (timeout 45s) dengan webhook secret server-side.
5. Simpan pesan user & balasan asisten ke \`chat_conversations\` / \`chat_messages\`, update status \`handover\` bila perlu alih ke CS WhatsApp, lalu enkripsi response.`,
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        parameters: [
          {
            name: "X-Encrypted",
            in: "header",
            required: true,
            description: "Wajib 1 untuk enkripsi AES-256-CBC + HMAC-SHA256",
            schema: { type: "string", example: "1" }
          },
          {
            name: "X-Encryption",
            in: "header",
            required: false,
            schema: { type: "string", example: "AES-256-CBC" }
          }
        ],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: {
                $ref: "#/components/schemas/RestCryptoEnvelope"
              }
            }
          }
        },
        responses: {
          "200": {
            description: "Balasan AI berhasil dihasilkan & disimpan. Response dibungkus RestCryptoEnvelope (header X-Encrypted: 1) berisi { conversation_id, message, handover, action }.",
            headers: {
              "X-Encrypted": { schema: { type: "string", example: "1" } },
              "X-Encryption": { schema: { type: "string", example: "AES-256-CBC" } }
            },
            content: {
              "application/json": {
                schema: {
                  $ref: "#/components/schemas/RestCryptoEnvelope"
                }
              }
            }
          },
          "400": {
            description: "Payload terenkripsi invalid atau validasi gagal (invalid_input)."
          },
          "401": {
            description: "JWT tidak valid/anonymous (unauthorized) atau akun nonaktif (account_inactive)."
          },
          "404": {
            description: "Percakapan tidak ditemukan (conversation_not_found)."
          },
          "409": {
            description: "Pesan duplikat masih diproses (in_progress) atau percakapan sudah ditutup (conversation_closed)."
          },
          "429": {
            description: "Rate limit terlampaui (rate_limited, 5/menit atau 100/hari) beserta field retry_after (detik)."
          },
          "502": {
            description: "Layanan AI upstream gagal merespons (ai_unavailable)."
          },
          "504": {
            description: "Layanan AI upstream melewati batas waktu 45 detik (ai_timeout)."
          }
        }
      }
    },
    "/functions/v1/client-error-log": {
      post: {
        tags: ["System: Edge Functions & Logging"],
        summary: "Edge Function: Client 5xx Error Logger",
        description: `Menerima laporan kesalahan server HTTP \`500-599\` yang dialami oleh client Flutter.
Menvalidasi Bearer/anon authorization header, membatasi rate limit (\`30/menit\` per source/path atau \`5/menit\` untuk signature error duplikat), menuliskan log ke console Edge Function, dan menyimpan record ke \`public.error_logs\` via service_role.`,
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: {
                $ref: "#/components/schemas/ClientErrorLogRequest"
              }
            }
          }
        },
        responses: {
          "202": {
            description: "Error log diterima dan disimpan.",
            content: {
              "application/json": {
                schema: {
                  type: "object",
                  properties: {
                    accepted: { type: "boolean", example: true }
                  }
                }
              }
            }
          },
          "400": {
            description: "Payload log error tidak valid (source harus flutter_client atau status_code di luar rentang 500-599)."
          },
          "401": {
            description: "Authorization header / token tidak valid."
          },
          "429": {
            description: "Rate limit logging client terlampaui."
          }
        }
      }
    },
    "/functions/v1/delete-account": {
      post: {
        tags: ["Screen: Settings & Profile", "System: Edge Functions & Logging"],
        summary: "Edge Function: Permanent Account Deletion",
        description: `Menghapus akun pengguna secara permanen sesuai syarat Apple App Store Guideline 5.1.1(v) & Google Play User Data Policy.
Alur sisi server:
1. Validasi JWT user aktif dari header \`Authorization: Bearer <token>\`.
2. Hapus foto profil pengguna di bucket \`profile-photos/{user_id}/*\` (best-effort cleanup).
3. Hapus user pada \`auth.users\` melalui Admin API (\`deleteUser\`), yang memicu cascade delete ke \`profiles\`, \`appointments\`, \`user_memberships\`, \`user_vouchers\`, \`reward_point_events\`, \`chat_conversations\`, \`chat_messages\`, dan \`payment_transactions\`.`,
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        responses: {
          "200": {
            description: "Akun berhasil dihapus secara permanen.",
            content: {
              "application/json": {
                schema: {
                  type: "object",
                  properties: {
                    success: { type: "boolean", example: true }
                  }
                }
              }
            }
          },
          "401": {
            description: "Token JWT tidak ditemukan atau tidak valid."
          },
          "500": {
            description: "Gagal menghapus akun pada Auth Admin API.",
            content: {
              "application/json": {
                schema: { $ref: "#/components/schemas/EdgeFunctionErrorResponse" }
              }
            }
          },
          "503": {
            description: "Konfigurasi server Supabase tidak lengkap."
          }
        }
      }
    },
    "/functions/v1/send-otp": {
      post: {
        tags: ["Screen: OTP Verification", "Screen: PIN Verification & Forgot PIN", "Screen: Change Contact", "System: Edge Functions & Logging"],
        summary: "Edge Function: Send OTP via WhatsApp (Primary) / SMS (Fallback)",
        description: `Mengirimkan kode OTP 4–6 digit melalui **WhatsApp** (Meta WhatsApp Cloud API atau gateway HTTP) sebagai saluran utama, dengan cadangan resmi **SMS** (Twilio atau gateway SMS HTTP).
Mendukung mode \`channel\`: \`auto\` (WhatsApp lalu fallback SMS bila WhatsApp gagal), \`whatsapp\`, atau \`sms\`.
Dilengkapi rate limiting (\`45 detik\` cooldown antar kirim dan maks \`5 kirim / 15 menit\` per nomor + purpose), hash SHA-256 ke tabel \`public.otp_codes\` (berlaku \`300 detik\`), serta bypass \`OTP_DEMO_PHONE\`/\`OTP_DEMO_CODE\` untuk reviewer App Store / Play Store.
Jika belum ada secret provider WhatsApp maupun SMS yang dikonfigurasi, mengembalikan HTTP \`503\` \`{ error: "otp_provider_not_configured" }\` sehingga client dapat fallback ke mode demo lokal.`,
        security: [{ ApiKeyAuth: [] }],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: { $ref: "#/components/schemas/EdgeSendOtpRequest" }
            }
          }
        },
        responses: {
          "200": {
            description: "OTP berhasil dikirim ke saluran WhatsApp atau SMS.",
            content: {
              "application/json": {
                schema: { $ref: "#/components/schemas/EdgeSendOtpResponse" }
              }
            }
          },
          "400": {
            description: "Nomor HP Indonesia tidak valid atau channel tidak didukung (`invalid_phone` / `invalid_channel`)."
          },
          "429": {
            description: "Cooldown 45 detik aktif atau batas 5 permintaan/15 menit terlampaui (menyertakan header `Retry-After`)."
          },
          "502": {
            description: "Provider WhatsApp/SMS mengembalikan kegagalan pengiriman (`otp_delivery_failed`)."
          },
          "503": {
            description: "Provider OTP belum dikonfigurasi (`otp_provider_not_configured`)."
          }
        }
      }
    },
    "/functions/v1/verify-otp": {
      post: {
        tags: ["Screen: OTP Verification", "Screen: PIN Verification & Forgot PIN", "Screen: Change Contact", "System: Edge Functions & Logging"],
        summary: "Edge Function: Verify Server-Side OTP",
        description: `Memvalidasi kode OTP 4–6 digit terhadap hash SHA-256 aktif di \`public.otp_codes\` secara constant-time comparison.
Maksimal 3 percobaan salah (\`max_attempts = 3\`), kedaluwarsa 5 menit, dan otomatis menandai \`consumed_at\` ketika cocok. Mendukung \`OTP_DEMO_PHONE\`/\`OTP_DEMO_CODE\` dan mengembalikan \`503\` \`otp_provider_not_configured\` saat secret provider belum diisi.`,
        security: [{ ApiKeyAuth: [] }],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: { $ref: "#/components/schemas/EdgeVerifyOtpRequest" }
            }
          }
        },
        responses: {
          "200": {
            description: "Kode OTP valid.",
            content: {
              "application/json": {
                schema: { $ref: "#/components/schemas/EdgeVerifyOtpResponse" }
              }
            }
          },
          "400": {
            description: "Input tidak valid, OTP tidak ditemukan, kedaluwarsa, atau kode salah (`invalid_otp` dengan `attempts_remaining`)."
          },
          "429": {
            description: "Terlalu banyak percobaan gagal (`too_many_attempts`)."
          },
          "503": {
            description: "Provider OTP belum dikonfigurasi (`otp_provider_not_configured`)."
          }
        }
      }
    },
    "/functions/v1/midtrans-create-transaction": {
      post: {
        tags: ["Screen: Reservation Flow", "Screen: Settle Payment", "Screen: Membership VIP", "Payment Gateway: Midtrans"],
        summary: "Edge Function: Create Midtrans Transaction (Core API & Snap)",
        description: `Membuat transaksi pembayaran Midtrans untuk reservasi janji temu (\`appointment\`), pelunasan DP (\`settlement\`), atau aktivasi VIP Membership (\`membership\`), lalu menyimpan record ke \`public.payment_transactions\`.
- **Core API (\`/v2/charge\`)**: \`qris\` (mengembalikan \`qr_string\`), \`gopay\`, \`shopeepay\` (mengembalikan \`deeplink_url\` / QR), serta Virtual Account \`bca\`, \`bni\`, \`bri\`, \`permata\`, dan \`mandiri\` (echannel biller + bill key).
- **Snap API**: \`ovo\`, \`card\`, atau metode lainnya (mengembalikan \`snap_token\` dan \`snap_redirect_url\`).
Jika secret \`MIDTRANS_SERVER_KEY\` belum disetel, mengembalikan HTTP \`503\` \`{ error: "midtrans_not_configured" }\` agar aplikasi tetap bisa berjalan dengan mode demo lokal.`,
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: { $ref: "#/components/schemas/MidtransCreateTransactionRequest" }
            }
          }
        },
        responses: {
          "200": {
            description: "Transaksi Midtrans berhasil dibuat dan tersimpan sebagai `pending`.",
            content: {
              "application/json": {
                schema: { $ref: "#/components/schemas/MidtransCreateTransactionResponse" }
              }
            }
          },
          "400": {
            description: "Parameter `reference_type` atau `gross_amount` tidak valid."
          },
          "401": {
            description: "Token JWT pengguna tidak valid."
          },
          "502": {
            description: "Gateway Midtrans menolak pembuatan charge/snap transaction."
          },
          "503": {
            description: "Secret `MIDTRANS_SERVER_KEY` belum dikonfigurasi (`midtrans_not_configured`)."
          }
        }
      }
    },
    "/functions/v1/midtrans-webhook": {
      post: {
        tags: ["Payment Gateway: Midtrans", "System: Edge Functions & Logging"],
        summary: "Edge Function: Midtrans Payment Notification Webhook",
        description: `Menerima HTTP notification dari server Midtrans, memverifikasi \`signature_key = SHA512(order_id + status_code + gross_amount + MIDTRANS_SERVER_KEY)\`, memperbarui status pada \`public.payment_transactions\`, dan saat status menjadi \`settlement\`/\`capture\` otomatis menjalankan efek bisnis:
- \`appointment\` -> update \`appointments.payment_status\` (lunas / DP paid) dan \`paid_at\`.
- \`settlement\` -> memanggil pelunasan sisa DP pada \`appointments\`.
- \`membership\` -> memanggil RPC \`public.activate_paid_membership\`.`,
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: { $ref: "#/components/schemas/MidtransWebhookRequest" }
            }
          }
        },
        responses: {
          "200": {
            description: "Webhook terverifikasi dan diproses.",
            content: {
              "application/json": {
                schema: {
                  type: "object",
                  properties: {
                    ok: { type: "boolean", example: true },
                    status: { type: "string", example: "settlement" }
                  }
                }
              }
            }
          },
          "400": { description: "Payload webhook tidak lengkap." },
          "403": { description: "Signature SHA-512 tidak valid (`invalid_signature`)." },
          "404": { description: "Order ID tidak ditemukan pada `payment_transactions`." },
          "503": { description: "`MIDTRANS_SERVER_KEY` belum dikonfigurasi." }
        }
      }
    },
    "/functions/v1/midtrans-status": {
      post: {
        tags: ["Screen: Reservation Flow", "Screen: Settle Payment", "Screen: Membership VIP", "Payment Gateway: Midtrans"],
        summary: "Edge Function: Sync & Check Midtrans Order Status",
        description: `Mengecek status terbaru \`order_id\` milik user aktif. Jika status di \`payment_transactions\` masih \`pending\` dan \`MIDTRANS_SERVER_KEY\` tersedia, fungsi melakukan sinkronisasi langsung ke Midtrans \`GET /v2/{order_id}/status\` serta menerapkan settlement otomatis apabila sudah terbayar.`,
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: { $ref: "#/components/schemas/MidtransStatusRequest" }
            }
          }
        },
        responses: {
          "200": {
            description: "Status transaksi saat ini.",
            content: {
              "application/json": {
                schema: { $ref: "#/components/schemas/MidtransStatusResponse" }
              }
            }
          },
          "400": { description: "`order_id` wajib diisi." },
          "401": { description: "Token JWT tidak valid." },
          "404": { description: "Order tidak ditemukan untuk user aktif." }
        }
      }
    },

    // -------------------------------------------------------------------------
    // REST API: ERROR_LOGS TABLE
    // -------------------------------------------------------------------------
    "/rest/v1/error_logs": {
      get: {
        tags: ["System: Edge Functions & Logging"],
        summary: "GET Error Logs (Admin Audit)",
        description: "Mengambil daftar riwayat error 5xx dari tabel `public.error_logs` (hanya dapat diakses oleh service_role atau admin).",
        security: [{ ApiKeyAuth: [] }],
        parameters: [
          {
            name: "order",
            in: "query",
            schema: { type: "string", example: "received_at.desc" }
          },
          {
            name: "limit",
            in: "query",
            schema: { type: "integer", example: 50 }
          }
        ],
        responses: {
          "200": {
            description: "Daftar error log.",
            content: {
              "application/json": {
                schema: {
                  type: "array",
                  items: {
                    $ref: "#/components/schemas/ErrorLog"
                  }
                }
              }
            }
          }
        }
      },
      post: {
        tags: ["System: Edge Functions & Logging"],
        summary: "POST Error Log (Direct Insert)",
        description: "Memasukkan baris error log langsung ke tabel `public.error_logs`.",
        security: [{ ApiKeyAuth: [] }],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: {
                $ref: "#/components/schemas/ErrorLogInsertRequest"
              }
            }
          }
        },
        responses: {
          "201": {
            description: "Log error berhasil disimpan."
          }
        }
      }
    },

    // -------------------------------------------------------------------------
    // STORAGE API: PROFILE PHOTOS BUCKET
    // -------------------------------------------------------------------------
    "/storage/v1/object/profile-photos/{userId}/{fileName}": {
      post: {
        tags: ["Storage: Profile Photos", "Screen: Edit Profile", "Screen: Profile Completion & Sign Up"],
        summary: "Upload Foto Profil",
        description: `Mengunggah file gambar avatar foto profil pengguna ke bucket Supabase Storage \`profile-photos\`.
Hanya file JPEG dan PNG dengan ukuran maksimum 50MB yang diizinkan.`,
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        parameters: [
          {
            name: "userId",
            in: "path",
            required: true,
            description: "UUID pengguna pemilik file (wajib cocok dengan auth.uid)",
            schema: { type: "string", example: "550e8400-e29b-41d4-a716-446655440000" }
          },
          {
            name: "fileName",
            in: "path",
            required: true,
            description: "Nama file gambar (misalnya avatar.jpg)",
            schema: { type: "string", example: "avatar.jpg" }
          }
        ],
        requestBody: {
          required: true,
          content: {
            "image/jpeg": {
              schema: { type: "string", format: "binary" }
            },
            "image/png": {
              schema: { type: "string", format: "binary" }
            }
          }
        },
        responses: {
          "200": {
            description: "Foto berhasil diunggah.",
            content: {
              "application/json": {
                schema: {
                  type: "object",
                  properties: {
                    Key: { type: "string", example: "profile-photos/550e8400.../avatar.jpg" }
                  }
                }
              }
            }
          }
        }
      },
      get: {
        tags: ["Storage: Profile Photos", "Screen: Home & Dashboard", "Screen: Settings & Profile"],
        summary: "Download / Akses Foto Profil Publik",
        description: "Mengambil data gambar avatar foto profil pengguna dari public storage.",
        parameters: [
          {
            name: "userId",
            in: "path",
            required: true,
            schema: { type: "string", example: "550e8400-e29b-41d4-a716-446655440000" }
          },
          {
            name: "fileName",
            in: "path",
            required: true,
            schema: { type: "string", example: "avatar.jpg" }
          }
        ],
        responses: {
          "200": {
            description: "File gambar binary.",
            content: {
              "image/jpeg": { schema: { type: "string", format: "binary" } },
              "image/png": { schema: { type: "string", format: "binary" } }
            }
          },
          "404": {
            description: "File gambar tidak ditemukan."
          }
        }
      },
      delete: {
        tags: ["Storage: Profile Photos", "Screen: Edit Profile"],
        summary: "Hapus Foto Profil",
        description: "Menghapus file gambar avatar dari bucket `profile-photos`.",
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        parameters: [
          {
            name: "userId",
            in: "path",
            required: true,
            schema: { type: "string", example: "550e8400-e29b-41d4-a716-446655440000" }
          },
          {
            name: "fileName",
            in: "path",
            required: true,
            schema: { type: "string", example: "avatar.jpg" }
          }
        ],
        responses: {
          "200": {
            description: "Foto profil berhasil dihapus."
          }
        }
      }
    },

    // -------------------------------------------------------------------------
    // REST API: MEMBERSHIP, REWARD, & AI CHAT TABLES (READ-ONLY VIA RLS)
    // -------------------------------------------------------------------------
    "/rest/v1/membership_plans": {
      get: {
        tags: ["Screen: Membership VIP"],
        summary: "GET Membership Plans (Paket VIP Aktif)",
        description: "Mengambil daftar paket langganan dari `public.membership_plans` yang aktif (`is_active = true`).",
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        parameters: [
          { name: "select", in: "query", schema: { type: "string", default: "*" } }
        ],
        responses: {
          "200": {
            description: "Daftar paket membership aktif.",
            content: {
              "application/json": {
                schema: { type: "array", items: { $ref: "#/components/schemas/MembershipPlan" } }
              }
            }
          }
        }
      }
    },
    "/rest/v1/user_memberships": {
      get: {
        tags: ["Screen: Membership VIP"],
        summary: "GET User Memberships (Langganan VIP Milik Sendiri)",
        description: "Mengambil riwayat/status langganan VIP dari `public.user_memberships` milik user aktif (`user_id = auth.uid()`). Penulisan dikelola eksklusif oleh RPC `purchase_kedota_membership`.",
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        parameters: [
          { name: "select", in: "query", schema: { type: "string", default: "*" } }
        ],
        responses: {
          "200": {
            description: "Daftar langganan membership milik user.",
            content: {
              "application/json": {
                schema: { type: "array", items: { $ref: "#/components/schemas/UserMembership" } }
              }
            }
          }
        }
      }
    },
    "/rest/v1/reward_vouchers": {
      get: {
        tags: ["Screen: Reward & Voucher"],
        summary: "GET Reward Vouchers (Katalog Voucher Aktif)",
        description: "Mengambil daftar katalog voucher aktif dari `public.reward_vouchers` (`is_active = true`).",
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        parameters: [
          { name: "select", in: "query", schema: { type: "string", default: "*" } }
        ],
        responses: {
          "200": {
            description: "Daftar katalog voucher aktif.",
            content: {
              "application/json": {
                schema: { type: "array", items: { $ref: "#/components/schemas/RewardVoucherRow" } }
              }
            }
          }
        }
      }
    },
    "/rest/v1/user_vouchers": {
      get: {
        tags: ["Screen: Reward & Voucher", "Screen: Reservation Flow"],
        summary: "GET User Vouchers (Voucher Dimiliki User)",
        description: "Mengambil daftar voucher milik user aktif (`user_id = auth.uid()`) dari `public.user_vouchers`. Penukaran/pemakaian dilakukan eksklusif melalui SECURITY DEFINER RPC.",
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        parameters: [
          { name: "select", in: "query", schema: { type: "string", default: "*" } }
        ],
        responses: {
          "200": {
            description: "Daftar voucher milik user.",
            content: {
              "application/json": {
                schema: { type: "array", items: { $ref: "#/components/schemas/UserVoucherRow" } }
              }
            }
          }
        }
      }
    },
    "/rest/v1/reward_point_events": {
      get: {
        tags: ["Screen: Point History", "Screen: Reward & Voucher"],
        summary: "GET Reward Point Events (Ledger Poin Milik Sendiri)",
        description: "Mengambil catatan ledger poin reward milik user aktif (`user_id = auth.uid()`) dari `public.reward_point_events`.",
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        parameters: [
          { name: "order", in: "query", schema: { type: "string", example: "created_at.desc" } },
          { name: "select", in: "query", schema: { type: "string", default: "*" } }
        ],
        responses: {
          "200": {
            description: "Daftar event transaksi poin user.",
            content: {
              "application/json": {
                schema: { type: "array", items: { $ref: "#/components/schemas/RewardPointEvent" } }
              }
            }
          }
        }
      }
    },
    "/rest/v1/chat_conversations": {
      get: {
        tags: ["Screen: AI Virtual Assistant"],
        summary: "GET Chat Conversations (Riwayat Sesi Chatbot AI)",
        description: "Mengambil sesi percakapan AI Chatbot milik user aktif (`user_id = auth.uid()`) dari `public.chat_conversations`. Penulisan pesan hanya dilakukan oleh Edge Function `ai-chat`.",
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        parameters: [
          { name: "order", in: "query", schema: { type: "string", example: "last_message_at.desc" } },
          { name: "limit", in: "query", schema: { type: "integer", example: 1 } },
          { name: "select", in: "query", schema: { type: "string", default: "id,status,last_message_at" } }
        ],
        responses: {
          "200": {
            description: "Daftar percakapan milik user.",
            content: {
              "application/json": {
                schema: { type: "array", items: { $ref: "#/components/schemas/ChatConversation" } }
              }
            }
          }
        }
      }
    },
    "/rest/v1/chat_messages": {
      get: {
        tags: ["Screen: AI Virtual Assistant"],
        summary: "GET Chat Messages (Daftar Pesan Percakapan AI)",
        description: "Mengambil daftar pesan percakapan milik user aktif (`user_id = auth.uid()`) dari `public.chat_messages`.",
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        parameters: [
          { name: "conversation_id", in: "query", schema: { type: "string", example: "eq.550e8400-e29b-41d4-a716-446655440000" } },
          { name: "order", in: "query", schema: { type: "string", example: "created_at.asc" } },
          { name: "select", in: "query", schema: { type: "string", default: "id,role,content,created_at,metadata,client_message_id" } }
        ],
        responses: {
          "200": {
            description: "Daftar pesan dalam percakapan.",
            content: {
              "application/json": {
                schema: { type: "array", items: { $ref: "#/components/schemas/ChatMessage" } }
              }
            }
          }
        }
      }
    },
    "/rest/v1/payment_transactions": {
      get: {
        tags: ["Payment Gateway: Midtrans", "Screen: Reservation Flow", "Screen: Settle Payment", "Screen: Membership VIP"],
        summary: "GET Payment Transactions (Riwayat Transaksi Midtrans User)",
        description: "Mengambil daftar transaksi pembayaran milik user aktif (`user_id = auth.uid()`) dari `public.payment_transactions` (RLS `SELECT` owner-only). Catatan: tabel `public.otp_codes` hanya diakses secara internal oleh `service_role` dan tidak memiliki akses REST untuk `anon`/`authenticated`.",
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        parameters: [
          { name: "order_id", in: "query", schema: { type: "string", example: "eq.KDT-1764700000000-AB12CD34" } },
          { name: "order", in: "query", schema: { type: "string", example: "created_at.desc" } },
          { name: "select", in: "query", schema: { type: "string", default: "order_id,reference_type,reference_id,payment_method,gross_amount,status,payment_type,expired_at,paid_at,created_at" } }
        ],
        responses: {
          "200": {
            description: "Daftar transaksi pembayaran Midtrans milik pengguna.",
            content: {
              "application/json": {
                schema: { type: "array", items: { $ref: "#/components/schemas/PaymentTransaction" } }
              }
            }
          }
        }
      }
    },

    // -------------------------------------------------------------------------
    // RPC FUNCTIONS: AUTH, RLS PRIVACY & BOOKING SLOT CHECKS
    // -------------------------------------------------------------------------
    "/rest/v1/rpc/check_phone_account_status": {
      post: {
        tags: ["Auth & RLS Privacy RPCs", "Screen: Sign In", "Screen: Change Contact"],
        summary: "RPC: Check Phone Account Status",
        description: "Memeriksa apakah nomor telepon sudah terdaftar (memanggil `public.check_phone_account_status(p_phone)`). Mengembalikan status pendaftaran, flag `is_own`/`is_dormant`/`has_pin_hash`, serta `masked_email` tanpa mengekspos kolom PII mentah ke `anon`.",
        security: [{ ApiKeyAuth: [] }],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: {
                type: "object",
                required: ["p_phone"],
                properties: {
                  p_phone: { type: "string", example: "+6281234567890" }
                }
              }
            }
          }
        },
        responses: {
          "200": {
            description: "Status pendaftaran nomor telepon.",
            content: {
              "application/json": {
                schema: { $ref: "#/components/schemas/PhoneAccountStatusResponse" }
              }
            }
          }
        }
      }
    },
    "/rest/v1/rpc/is_email_registered": {
      post: {
        tags: ["Auth & RLS Privacy RPCs", "Screen: Profile Completion & Sign Up", "Screen: Change Contact"],
        summary: "RPC: Is Email Registered",
        description: "Mengecek ketersediaan alamat email kontak secara privat (tidak menghitung akun aktif milik user yang sedang login). Dapat dipanggil oleh `anon` maupun `authenticated`.",
        security: [{ ApiKeyAuth: [] }],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: {
                type: "object",
                required: ["p_email"],
                properties: {
                  p_email: { type: "string", format: "email", example: "budi.santoso@gmail.com" }
                }
              }
            }
          }
        },
        responses: {
          "200": {
            description: "Boolean true jika email sudah digunakan pengguna lain.",
            content: {
              "application/json": {
                schema: { type: "boolean", example: false }
              }
            }
          }
        }
      }
    },
    "/rest/v1/rpc/is_medical_code_available": {
      post: {
        tags: ["Auth & RLS Privacy RPCs", "Screen: Profile Completion & Sign Up"],
        summary: "RPC: Is Medical Code Available",
        description: "Mengecek keunikan nomor rekam medis (`KDT-XXXXXXXXXXXX`) sebelum insert profil baru.",
        security: [{ ApiKeyAuth: [] }],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: {
                type: "object",
                required: ["p_code"],
                properties: {
                  p_code: { type: "string", example: "KDT-A1B2C3D4E5F6" }
                }
              }
            }
          }
        },
        responses: {
          "200": {
            description: "Boolean true jika kode rekam medis belum dipakai.",
            content: {
              "application/json": {
                schema: { type: "boolean", example: true }
              }
            }
          }
        }
      }
    },
    "/rest/v1/rpc/resolve_login_auth_email": {
      post: {
        tags: ["Auth & RLS Privacy RPCs", "Screen: Sign In", "Screen: PIN Verification & Forgot PIN"],
        summary: "RPC: Resolve Login Auth Email (Server-Side PIN Verification)",
        description: "Memvalidasi nomor telepon + SHA-256 `pin_hash` di sisi server dan mengembalikan daftar kandidat `auth_emails` internal hanya bila PIN cocok (`matched = true`), sehingga tabel `profiles` tetap tertutup bagi `anon`.",
        security: [{ ApiKeyAuth: [] }],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: {
                type: "object",
                required: ["p_phone", "p_pin_hash"],
                properties: {
                  p_phone: { type: "string", example: "+6281234567890" },
                  p_pin_hash: { type: "string", example: "8c6976e5b5410415bde908bd4dee15dfb167a9c873fc4bb8a81f6f2ab448a918" },
                  p_legacy_pin_hash: { type: "string", nullable: true }
                }
              }
            }
          }
        },
        responses: {
          "200": {
            description: "Hasil resolusi autentikasi akun.",
            content: {
              "application/json": {
                schema: { $ref: "#/components/schemas/ResolveLoginAuthEmailResponse" }
              }
            }
          }
        }
      }
    },
    "/rest/v1/rpc/verify_profile_birth_date": {
      post: {
        tags: ["Auth & RLS Privacy RPCs", "Screen: PIN Verification & Forgot PIN"],
        summary: "RPC: Verify Profile Birth Date (Forgot PIN)",
        description: "Memverifikasi kecocokan tanggal lahir (`p_birth_date`) dengan nomor telepon terdaftar di server untuk alur Lupa PIN tanpa mengekspos baris profil.",
        security: [{ ApiKeyAuth: [] }],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: {
                type: "object",
                required: ["p_phone", "p_birth_date"],
                properties: {
                  p_phone: { type: "string", example: "+6281234567890" },
                  p_birth_date: { type: "string", format: "date", example: "1995-08-17" }
                }
              }
            }
          }
        },
        responses: {
          "200": {
            description: "Boolean true bila tanggal lahir cocok.",
            content: {
              "application/json": {
                schema: { type: "boolean", example: true }
              }
            }
          }
        }
      }
    },
    "/rest/v1/rpc/is_pin_same_as_stored": {
      post: {
        tags: ["Auth & RLS Privacy RPCs", "Screen: Change PIN", "Screen: PIN Verification & Forgot PIN"],
        summary: "RPC: Check If New PIN Equals Stored PIN",
        description: "Memeriksa apakah hash PIN baru sama dengan PIN tersimpan sebelum reset/ganti PIN tanpa membaca kolom `pin_hash` di client.",
        security: [{ ApiKeyAuth: [] }],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: {
                type: "object",
                required: ["p_phone", "p_pin_hash"],
                properties: {
                  p_phone: { type: "string", example: "+6281234567890" },
                  p_pin_hash: { type: "string", example: "8c6976e5b5410415bde908bd4dee15dfb167a9c873fc4bb8a81f6f2ab448a918" },
                  p_legacy_pin_hash: { type: "string", nullable: true }
                }
              }
            }
          }
        },
        responses: {
          "200": {
            description: "Boolean true bila hash PIN baru sama dengan hash tersimpan.",
            content: {
              "application/json": {
                schema: { type: "boolean", example: false }
              }
            }
          }
        }
      }
    },
    "/rest/v1/rpc/lookup_own_google_linked_profile": {
      post: {
        tags: ["Auth & RLS Privacy RPCs", "Screen: Sign In", "Screen: Profile Completion & Sign Up"],
        summary: "RPC: Lookup Own Google Linked Profile",
        description: "Mencari profil milik pengguna Google Sign-In yang sudah terautentikasi (baik ID langsung maupun profil nomor telepon dengan email terverifikasi yang sama) dan menyinkronkan `email_verified = true` di server.",
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        requestBody: {
          required: false,
          content: {
            "application/json": {
              schema: { type: "object", properties: {} }
            }
          }
        },
        responses: {
          "200": {
            description: "Objek `{ found, ... }` profil terhubung bila ditemukan.",
            content: {
              "application/json": {
                schema: {
                  type: "object",
                  properties: {
                    found: { type: "boolean", example: true },
                    is_profile_complete: { type: "boolean", example: true },
                    phone: { type: "string", nullable: true }
                  }
                }
              }
            }
          }
        }
      }
    },
    "/rest/v1/rpc/get_booked_appointment_times": {
      post: {
        tags: ["Auth & RLS Privacy RPCs", "Screen: Reservation Flow", "Screen: Reschedule Appointment"],
        summary: "RPC: Get Booked Appointment Time Slots",
        description: "Mengembalikan daftar jam (`HH:MM:SS`) yang sudah terpesan pada tanggal, layanan, dan cabang klinik tertentu tanpa mengekspos data pasien lain.",
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: {
                type: "object",
                required: ["p_date", "p_service_type", "p_clinic_name"],
                properties: {
                  p_date: { type: "string", format: "date", example: "2026-12-05" },
                  p_service_type: { type: "string", enum: ["Klinik", "Home Care"], example: "Klinik" },
                  p_clinic_name: { type: "string", example: "Klinik Kedota Malang Tunggulwulung" },
                  p_exclude_appointment_id: { type: "string", format: "uuid", nullable: true }
                }
              }
            }
          }
        },
        responses: {
          "200": {
            description: "Daftar jam slot terisi.",
            content: {
              "application/json": {
                schema: { type: "array", items: { type: "string", example: "10:00:00" } }
              }
            }
          }
        }
      }
    },
    "/rest/v1/rpc/is_appointment_time_available": {
      post: {
        tags: ["Auth & RLS Privacy RPCs", "Screen: Reservation Flow", "Screen: Reschedule Appointment"],
        summary: "RPC: Check Single Appointment Slot Availability",
        description: "Memverifikasi apakah satu kombinasi tanggal + jam + layanan + klinik masih tersedia.",
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: {
                type: "object",
                required: ["p_date", "p_time", "p_service_type", "p_clinic_name"],
                properties: {
                  p_date: { type: "string", format: "date", example: "2026-12-05" },
                  p_time: { type: "string", format: "time", example: "10:00:00" },
                  p_service_type: { type: "string", enum: ["Klinik", "Home Care"], example: "Klinik" },
                  p_clinic_name: { type: "string", example: "Klinik Kedota Malang Tunggulwulung" },
                  p_exclude_appointment_id: { type: "string", format: "uuid", nullable: true }
                }
              }
            }
          }
        },
        responses: {
          "200": {
            description: "Boolean true bila slot kosong.",
            content: {
              "application/json": {
                schema: { type: "boolean", example: true }
              }
            }
          }
        }
      }
    },

    // -------------------------------------------------------------------------
    // RPC FUNCTIONS: REWARD, VOUCHER, REFERRAL & MEMBERSHIP VIP
    // -------------------------------------------------------------------------
    "/rest/v1/rpc/get_reward_summary": {
      post: {
        tags: ["Screen: Reward & Voucher", "Screen: Reservation Flow"],
        summary: "RPC: Get Live Reward & Voucher Summary",
        description: `Menyelaraskan poin/membership user aktif (\`_sync_user_rewards\`, \`_sync_user_membership\`) dan mengembalikan ringkasan poin, tier (\`bronze\`/\`silver\`/\`gold\`/\`platinum\`), \`has_active_membership\`, katalog voucher aktif (termasuk item \`requires_membership = true\`), serta daftar \`owned_vouchers\`.`,
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        requestBody: {
          required: false,
          content: {
            "application/json": {
              schema: { type: "object", properties: {} }
            }
          }
        },
        responses: {
          "200": {
            description: "Ringkasan program Kedota Reward & voucher user.",
            content: {
              "application/json": {
                schema: { $ref: "#/components/schemas/RewardSummary" }
              }
            }
          }
        }
      }
    },
    "/rest/v1/rpc/get_reward_point_history": {
      post: {
        tags: ["Screen: Point History", "Screen: Reward & Voucher"],
        summary: "RPC: Get Reward Point History",
        description: "Menyelaraskan event poin terbaru dan mengembalikan array riwayat transaksi poin (`welcome_bonus`, `session_completed`, `daily_task`, `voucher_redeemed`, `adjustment`).",
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        requestBody: {
          required: false,
          content: {
            "application/json": {
              schema: { type: "object", properties: {} }
            }
          }
        },
        responses: {
          "200": {
            description: "Daftar event histori poin.",
            content: {
              "application/json": {
                schema: { type: "array", items: { $ref: "#/components/schemas/RewardPointEvent" } }
              }
            }
          }
        }
      }
    },
    "/rest/v1/rpc/sync_daily_task_points": {
      post: {
        tags: ["Screen: Home & Dashboard", "Screen: Reward & Voucher"],
        summary: "RPC: Sync Daily Task Points",
        description: "Menambah atau membatalkan `+10` poin untuk aktivitas latihan mandiri harian (`p_task_index` 0..10) berbasis tanggal WIB (`Asia/Jakarta`) dan mengembalikan saldo poin terbaru.",
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: {
                type: "object",
                required: ["p_task_index", "p_completed"],
                properties: {
                  p_task_index: { type: "integer", minimum: 0, maximum: 10, example: 0 },
                  p_completed: { type: "boolean", example: true }
                }
              }
            }
          }
        },
        responses: {
          "200": {
            description: "Saldo poin terbaru setelah sinkronisasi.",
            content: {
              "application/json": {
                schema: { type: "integer", example: 150 }
              }
            }
          }
        }
      }
    },
    "/rest/v1/rpc/redeem_reward_voucher": {
      post: {
        tags: ["Screen: Reward & Voucher"],
        summary: "RPC: Redeem Reward Voucher",
        description: "Menukar poin secara atomik untuk membeli voucher katalog (`p_voucher_id`). Menvalidasi kecukupan poin, sisa kuota (`total_quota`), serta memvalidasi status active membership VIP jika `requires_membership = true` atau kategori `membership`.",
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: {
                type: "object",
                required: ["p_voucher_id"],
                properties: {
                  p_voucher_id: { type: "string", format: "uuid", example: "a4b5c6d7-e8f9-4012-8345-6789abcdef01" }
                }
              }
            }
          }
        },
        responses: {
          "200": {
            description: "Voucher berhasil ditukar dan ditambahkan ke `user_vouchers`.",
            content: {
              "application/json": {
                schema: {
                  type: "object",
                  properties: {
                    user_voucher_id: { type: "string", format: "uuid" },
                    points_balance: { type: "integer", example: 40 },
                    voucher: { $ref: "#/components/schemas/RewardVoucherSummaryItem" }
                  }
                }
              }
            }
          },
          "400": {
            description: "Poin tidak cukup, kuota habis, atau memerlukan Kedota Care VIP Membership."
          }
        }
      }
    },
    "/rest/v1/rpc/consume_user_voucher_for_appointment": {
      post: {
        tags: ["Screen: Reservation Flow", "Screen: Reward & Voucher"],
        summary: "RPC: Consume Owned Voucher for Appointment",
        description: "Menandai satu baris `public.user_vouchers` milik user aktif sebagai `used` setelah reservasi janji temu berhasil dibuat.",
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: {
                type: "object",
                required: ["p_user_voucher_id", "p_appointment_id"],
                properties: {
                  p_user_voucher_id: { type: "string", format: "uuid" },
                  p_appointment_id: { type: "string", format: "uuid" }
                }
              }
            }
          }
        },
        responses: {
          "200": {
            description: "Boolean true jika voucher berhasil ditandai terpakai.",
            content: {
              "application/json": {
                schema: { type: "boolean", example: true }
              }
            }
          }
        }
      }
    },
    "/rest/v1/rpc/validate_booking_referral": {
      post: {
        tags: ["Screen: Reservation Flow"],
        summary: "RPC: Validate Booking Referral Code",
        description: "Memvalidasi kode referral teman (misalnya kode rekam medis `KDT-XXXXXXXXXXXX` atau kode promo referral), memastikan bukan kode milik sendiri, dan mengembalikan nilai diskon.",
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: {
                type: "object",
                required: ["p_code"],
                properties: {
                  p_code: { type: "string", example: "KDT-FRIEND123456" }
                }
              }
            }
          }
        },
        responses: {
          "200": {
            description: "Hasil validasi kode referral.",
            content: {
              "application/json": {
                schema: { $ref: "#/components/schemas/ValidateReferralResponse" }
              }
            }
          }
        }
      }
    },
    "/rest/v1/rpc/get_membership_summary": {
      post: {
        tags: ["Screen: Membership VIP"],
        summary: "RPC: Get Kedota Care VIP Membership Summary",
        description: "Mengambil status keanggotaan Kedota Care VIP, detail paket, tracking penghematan bulanan (`saved_this_month`), persentase target hemat, langganan aktif, dan daftar benefit voucher bulanan.",
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        requestBody: {
          required: false,
          content: {
            "application/json": {
              schema: { type: "object", properties: {} }
            }
          }
        },
        responses: {
          "200": {
            description: "Ringkasan live Kedota Care VIP Membership.",
            content: {
              "application/json": {
                schema: { $ref: "#/components/schemas/MembershipSummary" }
              }
            }
          }
        }
      }
    },
    "/rest/v1/rpc/purchase_kedota_membership": {
      post: {
        tags: ["Screen: Membership VIP"],
        summary: "RPC: Purchase / Activate Kedota Care VIP Membership",
        description: "Mengaktifkan langganan **Kedota Care VIP** (durasi 60 hari, 2 siklus benefit 30 harian), mencatat total + PPN 11%, langsung menerbitkan voucher benefit siklus 1 (`KDTMBR_FREE`, `KDTMBR_DISC15`, `KDTMBR_SHIP`), dan mengembalikan `MembershipSummary` terbaru.",
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: {
                type: "object",
                required: ["p_payment_method"],
                properties: {
                  p_payment_method: { type: "string", example: "qris" },
                  p_plan_code: { type: "string", default: "kedota_care_vip", example: "kedota_care_vip" }
                }
              }
            }
          }
        },
        responses: {
          "200": {
            description: "Membership aktif dan ringkasan terbaru dikembalikan.",
            content: {
              "application/json": {
                schema: { $ref: "#/components/schemas/MembershipSummary" }
              }
            }
          }
        }
      }
    },
    "/rest/v1/rpc/activate_paid_membership": {
      post: {
        tags: ["Screen: Membership VIP", "Payment Gateway: Midtrans"],
        summary: "RPC (service_role): Activate Paid Membership After Midtrans Settlement",
        description: "Mengaktifkan langganan Kedota Care VIP untuk `p_user_id` setelah pembayaran Midtrans berstatus `settlement`/`capture`. Dipanggil oleh Edge Function `midtrans-webhook` atau `midtrans-status` menggunakan `service_role` (akses `anon` dan `authenticated` dicabut).",
        security: [{ BearerAuth: [] }, { ApiKeyAuth: [] }],
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: { $ref: "#/components/schemas/ActivatePaidMembershipRpcRequest" }
            }
          }
        },
        responses: {
          "204": {
            description: "Membership berhasil diaktifkan dan voucher siklus 1 disinkronkan."
          },
          "401": {
            description: "Ditolak bila dipanggil tanpa `service_role` key."
          }
        }
      }
    }
  },

  components: {
    securitySchemes: {
      BearerAuth: {
        type: "http",
        scheme: "bearer",
        bearerFormat: "JWT",
        description: "User Supabase Access Token (JWT) yang diperoleh setelah login/sign up."
      },
      ApiKeyAuth: {
        type: "apiKey",
        in: "header",
        name: "apikey",
        description: "Supabase Publishable Anon Key (didapat dari variabel SUPABASE_ANON_KEY)."
      }
    },
    schemas: {
      // -----------------------------------------------------------------------
      // TABLE 1: PROFILES (21 COLUMNS)
      // -----------------------------------------------------------------------
      Profile: {
        type: "object",
        description: "Skema lengkap baris tabel `public.profiles` (21 Kolom).",
        required: ["id", "signup_method", "status", "is_profile_complete", "email_verified", "created_at", "updated_at"],
        properties: {
          id: {
            type: "string",
            format: "uuid",
            description: "Primary Key yang merujuk ke tabel `auth.users(id)`",
            example: "550e8400-e29b-41d4-a716-446655440000"
          },
          phone: {
            type: "string",
            nullable: true,
            description: "Nomor telepon aktif pengguna (format standar internasional e.g. +6281234567890)",
            example: "+6281234567890"
          },
          full_name: {
            type: "string",
            nullable: true,
            description: "Nama lengkap pengguna / pasien",
            example: "Budi Santoso"
          },
          email: {
            type: "string",
            format: "email",
            nullable: true,
            description: "Alamat email kontak pengguna",
            example: "budi.santoso@gmail.com"
          },
          auth_email: {
            type: "string",
            format: "email",
            nullable: true,
            description: "Alamat email internal identitas login Supabase Auth",
            example: "081234567890@kedota.local"
          },
          pin_hash: {
            type: "string",
            nullable: true,
            description: "Hash SHA-256 dari 6-digit PIN keamanan pengguna",
            example: "8c6976e5b5410415bde908bd4dee15dfb167a9c873fc4bb8a81f6f2ab448a918"
          },
          birth_date: {
            type: "string",
            format: "date",
            nullable: true,
            description: "Tanggal lahir pasien (YYYY-MM-DD)",
            example: "1995-08-17"
          },
          gender: {
            type: "string",
            nullable: true,
            enum: ["Laki-laki", "Perempuan", "Lainnya", "male", "female"],
            description: "Jenis kelamin pasien",
            example: "Laki-laki"
          },
          signup_method: {
            type: "string",
            enum: ["phone", "google", "apple"],
            default: "phone",
            description: "Metode awal pendaftaran akun",
            example: "phone"
          },
          status: {
            type: "string",
            enum: ["active", "deactivated", "recycled"],
            default: "active",
            description: "Status keaktifan akun pengguna",
            example: "active"
          },
          is_profile_complete: {
            type: "boolean",
            default: false,
            description: "Penanda apakah pengguna telah menyelesaikan tahapan onboarding & pengisian profil awal",
            example: true
          },
          medical_code: {
            type: "string",
            nullable: true,
            description: "Nomor unik Rekam Medis Elektronik Pasien (format: KDT-XXXXXXXXXXXX)",
            example: "KDT-A1B2C3D4E5F6"
          },
          email_verified: {
            type: "boolean",
            default: false,
            description: "Status apakah email pengguna sudah lolos verifikasi OTP",
            example: true
          },
          profile_photo_url: {
            type: "string",
            format: "uri",
            nullable: true,
            description: "Tautan URL publik foto profil di Supabase Storage",
            example: "https://your-project-ref.supabase.co/storage/v1/object/public/profile-photos/550e8400.../avatar.jpg"
          },
          nik: {
            type: "string",
            nullable: true,
            description: "16 digit Nomor Induk Kependudukan (KTP) pasien",
            example: "3578011708950001"
          },
          address: {
            type: "string",
            nullable: true,
            description: "Alamat domisili lengkap pasien",
            example: "Jl. Soekarno Hatta No. 45, Lowokwaru, Kota Malang"
          },
          last_login_at: {
            type: "string",
            format: "date-time",
            nullable: true,
            description: "Waktu login terakhir pengguna",
            example: "2026-10-20T10:15:30Z"
          },
          phone_changed_at: {
            type: "string",
            format: "date-time",
            nullable: true,
            description: "Waktu terakhir nomor telepon diubah",
            example: "2026-10-18T14:22:10Z"
          },
          email_changed_at: {
            type: "string",
            format: "date-time",
            nullable: true,
            description: "Waktu terakhir alamat email diubah",
            example: "2026-10-19T09:05:00Z"
          },
          created_at: {
            type: "string",
            format: "date-time",
            description: "Waktu pembuatan record",
            example: "2026-10-01T08:00:00Z"
          },
          updated_at: {
            type: "string",
            format: "date-time",
            description: "Waktu pembaruan terakhir",
            example: "2026-10-20T10:15:30Z"
          }
        }
      },

      ProfileInsertRequest: {
        type: "object",
        required: ["id", "full_name", "phone"],
        properties: {
          id: { type: "string", format: "uuid", example: "550e8400-e29b-41d4-a716-446655440000" },
          phone: { type: "string", example: "+6281234567890" },
          full_name: { type: "string", example: "Budi Santoso" },
          email: { type: "string", format: "email", example: "budi.santoso@gmail.com" },
          auth_email: { type: "string", format: "email", example: "081234567890@kedota.local" },
          pin_hash: { type: "string", example: "8c6976e5b5410415bde908bd4dee15dfb167a9c873fc4bb8a81f6f2ab448a918" },
          birth_date: { type: "string", format: "date", example: "1995-08-17" },
          gender: { type: "string", enum: ["Laki-laki", "Perempuan", "Lainnya"], example: "Laki-laki" },
          signup_method: { type: "string", enum: ["phone", "google", "apple"], example: "phone" },
          status: { type: "string", enum: ["active", "deactivated", "recycled"], default: "active" },
          is_profile_complete: { type: "boolean", default: true },
          medical_code: { type: "string", example: "KDT-A1B2C3D4E5F6" },
          email_verified: { type: "boolean", default: false },
          profile_photo_url: { type: "string", nullable: true },
          nik: { type: "string", example: "3578011708950001" },
          address: { type: "string", example: "Jl. Soekarno Hatta No. 45, Lowokwaru, Kota Malang" }
        }
      },

      ProfileUpdateRequest: {
        type: "object",
        properties: {
          full_name: { type: "string", example: "Budi Santoso, S.Kom" },
          email: { type: "string", format: "email", example: "budi.santoso.baru@gmail.com" },
          phone: { type: "string", example: "+6281299998888" },
          birth_date: { type: "string", format: "date", example: "1995-08-17" },
          gender: { type: "string", enum: ["Laki-laki", "Perempuan", "Lainnya"] },
          nik: { type: "string", example: "3578011708950001" },
          address: { type: "string", example: "Jl. Ijen No. 12, Malang" },
          profile_photo_url: { type: "string", nullable: true },
          email_verified: { type: "boolean" },
          is_profile_complete: { type: "boolean" },
          medical_code: { type: "string" },
          status: { type: "string", enum: ["active", "deactivated", "recycled"] },
          last_login_at: { type: "string", format: "date-time" },
          phone_changed_at: { type: "string", format: "date-time" },
          email_changed_at: { type: "string", format: "date-time" }
        }
      },

      // -----------------------------------------------------------------------
      // TABLE 2: APPOINTMENTS (39 COLUMNS)
      // -----------------------------------------------------------------------
      Appointment: {
        type: "object",
        description: "Skema lengkap baris tabel `public.appointments` (39 Kolom).",
        required: [
          "id",
          "booker_id",
          "patient_is_self",
          "service_type",
          "appointment_date",
          "appointment_time",
          "session_count",
          "appointment_status",
          "payment_plan",
          "payment_status",
          "base_price",
          "travel_fee",
          "discount_amount",
          "discount_percent",
          "total_amount",
          "amount_due",
          "created_at",
          "updated_at"
        ],
        properties: {
          id: {
            type: "string",
            format: "uuid",
            description: "Primary Key identitas unik janji temu",
            example: "8f1e582e-64d5-455b-9d41-789a12bc34de"
          },
          booker_id: {
            type: "string",
            format: "uuid",
            description: "ID user pemesan (relasi ke auth.users(id))",
            example: "550e8400-e29b-41d4-a716-446655440000"
          },
          patient_is_self: {
            type: "boolean",
            default: true,
            description: "True jika reservasi untuk diri sendiri, false jika untuk keluarga/orang lain",
            example: true
          },
          patient_nik: {
            type: "string",
            nullable: true,
            description: "NIK KTP pasien",
            example: "3578011708950001"
          },
          patient_medical_code: {
            type: "string",
            nullable: true,
            description: "Nomor rekam medis pasien",
            example: "KDT-A1B2C3D4E5F6"
          },
          patient_full_name: {
            type: "string",
            nullable: true,
            description: "Nama lengkap pasien penerima layanan terapi",
            example: "Budi Santoso"
          },
          patient_birth_date: {
            type: "string",
            format: "date",
            nullable: true,
            description: "Tanggal lahir pasien (YYYY-MM-DD)",
            example: "1995-08-17"
          },
          patient_phone: {
            type: "string",
            nullable: true,
            description: "Nomor telepon/WhatsApp pasien",
            example: "+6281234567890"
          },
          patient_gender: {
            type: "string",
            nullable: true,
            description: "Jenis kelamin pasien",
            example: "Laki-laki"
          },
          patient_complaint: {
            type: "string",
            nullable: true,
            description: "Keluhan utama / sakit yang dirasakan pasien",
            example: "Nyeri punggung bawah (LBP) setelah mengangkat beban berat"
          },
          service_type: {
            type: "string",
            enum: ["Klinik", "Home Care"],
            description: "Jenis layanan fisioterapi",
            example: "Klinik"
          },
          clinic_name: {
            type: "string",
            nullable: true,
            description: "Nama cabang klinik (jika service_type = Klinik)",
            example: "Klinik Kedota Malang Tunggulwulung"
          },
          address: {
            type: "string",
            nullable: true,
            description: "Alamat lengkap penanganan (jika service_type = Home Care)",
            example: "Jl. Soekarno Hatta No. 45, Malang"
          },
          therapist_name: {
            type: "string",
            nullable: true,
            description: "Nama fisioterapis yang menangani pasien",
            example: "Dimas Pratama, S.Fis"
          },
          therapist_gender_preference: {
            type: "string",
            nullable: true,
            description: "Preferensi gender terapis yang diminta pasien (Laki-laki / Perempuan / Bebas)",
            example: "Laki-laki"
          },
          therapist_availability_requested: {
            type: "string",
            nullable: true,
            description: "Catatan waktu ketersediaan terapis yang diminta",
            example: "Pagi hari"
          },
          appointment_date: {
            type: "string",
            format: "date",
            description: "Tanggal janji temu terapi (YYYY-MM-DD)",
            example: "2026-10-25"
          },
          appointment_time: {
            type: "string",
            format: "time",
            description: "Waktu jam janji temu terapi (HH:MM:SS)",
            example: "10:00:00"
          },
          session_count: {
            type: "integer",
            enum: [1, 3, 6, 9],
            default: 1,
            description: "Jumlah paket sesi penanganan",
            example: 1
          },
          appointment_status: {
            type: "string",
            enum: ["upcoming", "completed", "expired", "cancelled"],
            default: "upcoming",
            description: "Status jalannya janji temu",
            example: "upcoming"
          },
          payment_plan: {
            type: "string",
            enum: ["full", "deposit"],
            default: "full",
            description: "Rencana skema pembayaran: Full (bayar lunas di awal) atau Deposit (DP)",
            example: "full"
          },
          payment_method: {
            type: "string",
            nullable: true,
            description: "Metode transaksi pembayaran yang dipilih",
            example: "Transfer Bank BCA"
          },
          payment_status: {
            type: "string",
            enum: ["paid", "pending", "failed", "expired"],
            default: "pending",
            description: "Status pembayaran transaksi",
            example: "paid"
          },
          base_price: {
            type: "integer",
            format: "int64",
            default: 0,
            description: "Harga pokok layanan dalam Rupiah",
            example: 250000
          },
          travel_fee: {
            type: "integer",
            format: "int64",
            default: 0,
            description: "Ongkos biaya transport Home Care dalam Rupiah",
            example: 0
          },
          discount_amount: {
            type: "integer",
            format: "int64",
            default: 0,
            description: "Besaran potongan diskon dalam Rupiah",
            example: 25000
          },
          discount_code: {
            type: "string",
            nullable: true,
            description: "Kode voucher promo yang digunakan",
            example: "NEWCLINIC10"
          },
          discount_percent: {
            type: "integer",
            default: 0,
            minimum: 0,
            maximum: 100,
            description: "Persentase potongan promo",
            example: 10
          },
          total_amount: {
            type: "integer",
            format: "int64",
            default: 0,
            description: "Total nominal keseluruhan tagihan",
            example: 225000
          },
          amount_due: {
            type: "integer",
            format: "int64",
            default: 0,
            description: "Sisa tagihan yang belum dibayar",
            example: 0
          },
          booking_code: {
            type: "string",
            nullable: true,
            description: "Kode booking unik rekam medis (e.g. EMR-YYYYMMDD-XXXX)",
            example: "EMR-20261025-A7F9"
          },
          clinical_note: {
            type: "string",
            nullable: true,
            description: "Catatan diagnosa dan progres klinis pasca-terapi",
            example: "Pasien menunjukkan perbaikan mobilitas lumbal, spasme erector spinae berkurang."
          },
          vas_score: {
            type: "integer",
            nullable: true,
            minimum: 0,
            maximum: 10,
            description: "Skor nyeri Visual Analog Scale (0 = tidak nyeri, 10 = nyeri sangat hebat)",
            example: 3
          },
          rom_score: {
            type: "integer",
            nullable: true,
            description: "Skor derajat Range of Motion (kelenturan sendi)",
            example: 85
          },
          mmt_score: {
            type: "integer",
            nullable: true,
            description: "Skor Manual Muscle Testing (kekuatan otot, skala 0-5)",
            example: 4
          },
          odi_score: {
            type: "integer",
            nullable: true,
            minimum: 0,
            maximum: 50,
            description: "Skor disabilitas Oswestry Disability Index",
            example: 12
          },
          therapist_recommendation: {
            type: "string",
            nullable: true,
            description: "Instruksi dan rekomendasi latihan rumahan dari fisioterapis",
            example: "Lakukan peregangan hamstring dan knee-to-chest 2x sehari selama 10 menit."
          },
          therapist_sipf: {
            type: "string",
            nullable: true,
            description: "Nomor Surat Izin Praktik Fisioterapis (SIPF)",
            example: "SIPF.35.78.2023.00192"
          },
          therapist_photo_url: {
            type: "string",
            format: "uri",
            nullable: true,
            description: "Foto profil terapis",
            example: "https://your-project-ref.supabase.co/storage/v1/object/public/therapists/dimas.jpg"
          },
          created_at: {
            type: "string",
            format: "date-time",
            description: "Waktu pembuatan record janji temu",
            example: "2026-10-20T11:00:00Z"
          },
          updated_at: {
            type: "string",
            format: "date-time",
            description: "Waktu update terakhir janji temu",
            example: "2026-10-20T11:00:00Z"
          }
        }
      },

      AppointmentInsertRequest: {
        type: "object",
        required: [
          "booker_id",
          "patient_is_self",
          "patient_full_name",
          "service_type",
          "appointment_date",
          "appointment_time",
          "session_count",
          "payment_plan",
          "payment_method",
          "base_price",
          "total_amount",
          "amount_due"
        ],
        properties: {
          booker_id: { type: "string", format: "uuid", example: "550e8400-e29b-41d4-a716-446655440000" },
          patient_is_self: { type: "boolean", default: true },
          patient_nik: { type: "string", example: "3578011708950001" },
          patient_medical_code: { type: "string", example: "KDT-A1B2C3D4E5F6" },
          patient_full_name: { type: "string", example: "Budi Santoso" },
          patient_birth_date: { type: "string", format: "date", example: "1995-08-17" },
          patient_phone: { type: "string", example: "+6281234567890" },
          patient_gender: { type: "string", example: "Laki-laki" },
          patient_complaint: { type: "string", example: "Nyeri leher tegang karena kerja komputer" },
          service_type: { type: "string", enum: ["Klinik", "Home Care"], example: "Klinik" },
          clinic_name: { type: "string", example: "Klinik Kedota Malang Tunggulwulung" },
          address: { type: "string", example: "Jl. Soekarno Hatta No. 45, Malang" },
          therapist_gender_preference: { type: "string", example: "Laki-laki" },
          therapist_availability_requested: { type: "string", example: "Pagi hari" },
          appointment_date: { type: "string", format: "date", example: "2026-10-25" },
          appointment_time: { type: "string", format: "time", example: "10:00:00" },
          session_count: { type: "integer", enum: [1, 3, 6, 9], default: 1 },
          payment_plan: { type: "string", enum: ["full", "deposit"], default: "full" },
          payment_method: { type: "string", example: "Transfer Bank BCA" },
          payment_status: { type: "string", enum: ["paid", "pending"], default: "paid" },
          appointment_status: { type: "string", default: "upcoming" },
          base_price: { type: "integer", format: "int64", example: 250000 },
          travel_fee: { type: "integer", format: "int64", example: 0 },
          discount_amount: { type: "integer", format: "int64", example: 25000 },
          discount_code: { type: "string", nullable: true, example: "NEWCLINIC10" },
          discount_percent: { type: "integer", example: 10 },
          total_amount: { type: "integer", format: "int64", example: 225000 },
          amount_due: { type: "integer", format: "int64", example: 0 }
        }
      },

      AppointmentUpdateRequest: {
        type: "object",
        properties: {
          appointment_status: {
            type: "string",
            enum: ["upcoming", "completed", "expired", "cancelled"],
            example: "cancelled"
          },
          booking_code: { type: "string", example: "EMR-20261025-A7F9" },
          clinical_note: { type: "string" },
          vas_score: { type: "integer", minimum: 0, maximum: 10 },
          rom_score: { type: "integer" },
          mmt_score: { type: "integer" },
          odi_score: { type: "integer", minimum: 0, maximum: 50 },
          therapist_recommendation: { type: "string" },
          therapist_sipf: { type: "string" },
          therapist_name: { type: "string" },
          therapist_photo_url: { type: "string" }
        }
      },

      // -----------------------------------------------------------------------
      // TABLE 3: ERROR_LOGS (8 COLUMNS)
      // -----------------------------------------------------------------------
      ErrorLog: {
        type: "object",
        description: "Skema lengkap baris tabel `public.error_logs` (8 Kolom).",
        required: ["id", "source", "method", "path", "status_code", "received_at"],
        properties: {
          id: {
            type: "integer",
            format: "int64",
            description: "Primary Key identity otomatis",
            example: 1042
          },
          source: {
            type: "string",
            description: "Sumber pengirim log error",
            example: "flutter_client"
          },
          method: {
            type: "string",
            description: "HTTP Method dari request yang gagal",
            example: "POST"
          },
          path: {
            type: "string",
            description: "Endpoint path yang menyebabkan server error",
            example: "/rest/v1/rpc/reschedule_appointment"
          },
          status_code: {
            type: "integer",
            minimum: 500,
            maximum: 599,
            description: "HTTP 5xx Server Error status code",
            example: 500
          },
          message: {
            type: "string",
            nullable: true,
            description: "Pesan detail exception / error",
            example: "PostgrestException: Appointment slot is unavailable"
          },
          platform: {
            type: "string",
            nullable: true,
            description: "Platform client",
            example: "android"
          },
          received_at: {
            type: "string",
            format: "date-time",
            description: "Timestamp waktu log diterima server",
            example: "2026-10-20T17:59:00Z"
          }
        }
      },

      ErrorLogInsertRequest: {
        type: "object",
        required: ["source", "method", "path", "status_code"],
        properties: {
          source: { type: "string", example: "flutter_client" },
          method: { type: "string", example: "POST" },
          path: { type: "string", example: "/rest/v1/appointments" },
          status_code: { type: "integer", minimum: 500, maximum: 599, example: 500 },
          message: { type: "string", example: "Internal database timeout" },
          platform: { type: "string", example: "android" }
        }
      },

      // -----------------------------------------------------------------------
      // AUTH & RPC SCHEMAS
      // -----------------------------------------------------------------------
      AuthPasswordLoginRequest: {
        type: "object",
        required: ["email", "password"],
        properties: {
          email: {
            type: "string",
            format: "email",
            description: "Email pengguna atau email identity telepon (e.g. 081234567890@kedota.local)",
            example: "081234567890@kedota.local"
          },
          password: {
            type: "string",
            description: "6-digit PIN keamanan akun",
            example: "123456"
          }
        }
      },

      AuthIdTokenLoginRequest: {
        type: "object",
        required: ["provider", "id_token"],
        properties: {
          provider: {
            type: "string",
            enum: ["google", "apple"],
            example: "google"
          },
          id_token: {
            type: "string",
            description: "OpenID Connect ID Token yang diperoleh dari Google Sign-In SDK",
            example: "eyJhbGciOiJSUzI1NiIs..."
          },
          access_token: {
            type: "string",
            nullable: true,
            description: "Google OAuth Access Token",
            example: "ya29.a0AfH6SM..."
          }
        }
      },

      AuthRefreshTokenRequest: {
        type: "object",
        required: ["refresh_token"],
        properties: {
          refresh_token: {
            type: "string",
            description: "Token refresh untuk memperbarui token sesi JWT",
            example: "d197df32-fa69-4f76-8809-548483b8d145"
          }
        }
      },

      AuthSignUpRequest: {
        type: "object",
        required: ["email", "password"],
        properties: {
          email: {
            type: "string",
            format: "email",
            example: "081234567890@kedota.local"
          },
          password: {
            type: "string",
            description: "6 digit PIN",
            example: "123456"
          },
          data: {
            type: "object",
            properties: {
              phone: { type: "string", example: "+6281234567890" },
              full_name: { type: "string", example: "Budi Santoso" },
              signup_method: { type: "string", example: "phone" }
            }
          }
        }
      },

      SendOtpRequest: {
        type: "object",
        properties: {
          phone: {
            type: "string",
            description: "Nomor telepon tujuan SMS/WhatsApp OTP",
            example: "+6281234567890"
          },
          email: {
            type: "string",
            format: "email",
            description: "Alamat email tujuan OTP",
            example: "budi@example.com"
          },
          channel: {
            type: "string",
            enum: ["sms", "whatsapp"],
            default: "sms"
          },
          shouldCreateUser: {
            type: "boolean",
            default: false
          }
        }
      },

      VerifyOtpRequest: {
        type: "object",
        required: ["token", "type"],
        properties: {
          token: {
            type: "string",
            description: "6 digit kode OTP",
            example: "123456"
          },
          type: {
            type: "string",
            enum: ["sms", "email", "recovery", "phone_change", "email_change"],
            example: "sms"
          },
          phone: {
            type: "string",
            example: "+6281234567890"
          },
          email: {
            type: "string",
            format: "email",
            example: "budi@example.com"
          }
        }
      },

      AuthSessionResponse: {
        type: "object",
        properties: {
          access_token: {
            type: "string",
            description: "Bearer JWT access token untuk otentikasi request berikutnya",
            example: "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9..."
          },
          token_type: { type: "string", example: "bearer" },
          expires_in: { type: "integer", example: 3600 },
          refresh_token: {
            type: "string",
            example: "d197df32-fa69-4f76-8809-548483b8d145"
          },
          user: {
            $ref: "#/components/schemas/AuthUser"
          }
        }
      },

      AuthUser: {
        type: "object",
        properties: {
          id: { type: "string", format: "uuid", example: "550e8400-e29b-41d4-a716-446655440000" },
          email: { type: "string", format: "email", example: "081234567890@kedota.local" },
          phone: { type: "string", example: "+6281234567890" },
          created_at: { type: "string", format: "date-time" },
          user_metadata: {
            type: "object",
            properties: {
              full_name: { type: "string", example: "Budi Santoso" },
              signup_method: { type: "string", example: "phone" }
            }
          }
        }
      },

      RescheduleRpcRequest: {
        type: "object",
        required: ["p_appointment_id", "p_appointment_date", "p_appointment_time"],
        properties: {
          p_appointment_id: {
            type: "string",
            format: "uuid",
            description: "UUID appointment yang ingin dijadwalkan ulang",
            example: "8f1e582e-64d5-455b-9d41-789a12bc34de"
          },
          p_appointment_date: {
            type: "string",
            format: "date",
            description: "Tanggal baru yang dipilih (YYYY-MM-DD)",
            example: "2026-10-28"
          },
          p_appointment_time: {
            type: "string",
            format: "time",
            description: "Jam baru yang dipilih (HH:MM:SS)",
            example: "14:00:00"
          }
        }
      },

      SettlePaymentRpcRequest: {
        type: "object",
        required: ["p_appointment_id", "p_payment_method"],
        properties: {
          p_appointment_id: {
            type: "string",
            format: "uuid",
            description: "UUID appointment yang ingin dilunasi tagihannya",
            example: "8f1e582e-64d5-455b-9d41-789a12bc34de"
          },
          p_payment_method: {
            type: "string",
            description: "Metode pembayaran pelunasan (e.g. 'Transfer Bank BCA', 'QRIS', 'Tunai')",
            example: "QRIS"
          }
        }
      },

      RestCryptoEnvelope: {
        type: "object",
        description: "Envelope payload terenkripsi AES-256-CBC + HMAC-SHA256 pada request & response 2xx untuk Edge Function update-pin dan ai-chat (header X-Encrypted: 1, X-Encryption: AES-256-CBC).",
        required: ["data", "iv", "sig"],
        properties: {
          data: {
            type: "string",
            description: "Ciphertext base64 AES-256-CBC PKCS7 dari payload JSON",
            example: "VGVzdEVuY3J5cHRpb25EYXRh..."
          },
          iv: {
            type: "string",
            description: "Initialization Vector 16-byte dalam format base64",
            example: "aXZFeGFtcGxlMTIzNDU2Nzg="
          },
          sig: {
            type: "string",
            description: "HMAC-SHA256 hex digest atas string '${iv}.${data}' untuk verifikasi integritas constant-time",
            example: "9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08"
          }
        }
      },

      UpdatePinPlainRequest: {
        type: "object",
        description: "Struktur JSON sebelum dienkripsi ke RestCryptoEnvelope untuk POST /functions/v1/update-pin.",
        required: ["new_pin_hash", "new_pin"],
        properties: {
          profile_id: { type: "string", format: "uuid", nullable: true, description: "Wajib saat mode authenticated bila phone tidak dikirim" },
          phone: { type: "string", nullable: true, example: "+6281234567890" },
          new_pin_hash: { type: "string", description: "64-hex SHA-256 hash PIN baru" },
          new_pin: { type: "string", description: "6-digit PIN baru (untuk sinkronisasi Auth password)" },
          allow_same_pin: { type: "boolean", default: false },
          birth_date: { type: "string", format: "date", nullable: true, description: "Wajib format YYYY-MM-DD pada Forgot PIN tanpa sesi JWT" }
        }
      },

      UpdatePinPlainResponse: {
        type: "object",
        description: "Struktur JSON setelah dekripsi response 200 RestCryptoEnvelope dari /functions/v1/update-pin.",
        properties: {
          success: { type: "boolean", example: true },
          profile: { $ref: "#/components/schemas/Profile" }
        }
      },

      AiChatPlainRequest: {
        type: "object",
        description: "Struktur JSON sebelum dienkripsi ke RestCryptoEnvelope untuk POST /functions/v1/ai-chat.",
        required: ["client_message_id", "message", "language"],
        properties: {
          conversation_id: { type: "string", format: "uuid", nullable: true },
          client_message_id: { type: "string", format: "uuid", description: "UUID v4 idempotensi per pesan user" },
          message: { type: "string", maxLength: 1000, example: "Jadwal fisioterapi saya kapan ya?" },
          language: { type: "string", enum: ["id", "en"], default: "id" },
          format: { type: "string", enum: ["plain", "wa"], default: "plain", description: "Format balasan AI. `wa`: boleh memakai markup gaya WhatsApp (*tebal*, _miring_, ~coret~, `kode`, daftar `- `/`1. `, kutipan `> `) yang dirender aplikasi. Nilai lain atau kosong: teks polos (aplikasi versi lama)." }
        }
      },

      ChatAction: {
        type: "object",
        properties: {
          type: { type: "string", enum: ["none", "open_booking", "open_whatsapp_cs"], example: "open_booking" },
          prefill: {
            type: "object",
            nullable: true,
            properties: {
              service_type: { type: "string", enum: ["Klinik", "Home Care"] },
              city: { type: "string", enum: ["Malang", "Surabaya", "Sidoarjo", "Surakarta", "Yogyakarta"] },
              complaint: { type: "string", maxLength: 100 }
            }
          }
        }
      },

      AiChatPlainResponse: {
        type: "object",
        description: "Struktur JSON setelah dekripsi response 200 RestCryptoEnvelope dari /functions/v1/ai-chat.",
        properties: {
          conversation_id: { type: "string", format: "uuid" },
          message: { $ref: "#/components/schemas/ChatMessage" },
          handover: { type: "boolean", example: false },
          action: { $ref: "#/components/schemas/ChatAction" }
        }
      },

      ClientErrorLogRequest: {
        type: "object",
        required: ["source", "method", "path", "status_code"],
        properties: {
          source: { type: "string", default: "flutter_client", example: "flutter_client" },
          method: { type: "string", example: "GET" },
          path: { type: "string", example: "/rest/v1/appointments" },
          status_code: { type: "integer", minimum: 500, maximum: 599, example: 502 },
          message: { type: "string", example: "Bad gateway from upstream database" },
          platform: { type: "string", example: "android" }
        }
      },

      ErrorResponse: {
        type: "object",
        properties: {
          code: { type: "string", example: "23505" },
          message: { type: "string", example: "Appointment slot is unavailable" },
          details: { type: "string", nullable: true },
          hint: { type: "string", nullable: true }
        }
      },

      EdgeFunctionErrorResponse: {
        type: "object",
        properties: {
          error: { type: "string", example: "Birth date verification failed" },
          detail: { type: "string", nullable: true },
          retry_after: { type: "integer", nullable: true, description: "Detik tunggu saat terkena rate limit 429" }
        }
      },

      PhoneAccountStatusResponse: {
        type: "object",
        properties: {
          is_registered: { type: "boolean", example: true },
          is_own: { type: "boolean", nullable: true, example: false },
          is_dormant: { type: "boolean", nullable: true, example: false },
          has_pin_hash: { type: "boolean", nullable: true, example: true },
          masked_email: { type: "string", nullable: true, example: "bu***@gmail.com" },
          status: { type: "string", nullable: true, example: "active" }
        }
      },

      ResolveLoginAuthEmailResponse: {
        type: "object",
        properties: {
          found: { type: "boolean", example: true },
          has_pin: { type: "boolean", example: true },
          matched: { type: "boolean", example: true },
          auth_emails: {
            type: "array",
            items: { type: "string", format: "email" },
            example: ["081234567890@kedota.local"]
          }
        }
      },

      MembershipPlan: {
        type: "object",
        description: "Baris tabel `public.membership_plans` (9 Kolom).",
        properties: {
          code: { type: "string", example: "kedota_care_vip" },
          name: { type: "string", example: "Kedota Care VIP" },
          subtitle: { type: "string", example: "Satu membership untuk layanan Home Care maupun Klinik" },
          price_amount: { type: "integer", example: 399000 },
          tax_percent: { type: "integer", example: 11 },
          tax_amount: { type: "integer", nullable: true, example: 43890 },
          total_amount: { type: "integer", nullable: true, example: 442890 },
          duration_days: { type: "integer", example: 60 },
          potential_monthly_savings: { type: "integer", example: 400000 },
          is_active: { type: "boolean", example: true },
          created_at: { type: "string", format: "date-time" }
        }
      },

      UserMembership: {
        type: "object",
        description: "Baris tabel `public.user_memberships` (11 Kolom).",
        properties: {
          id: { type: "string", format: "uuid" },
          user_id: { type: "string", format: "uuid" },
          plan_code: { type: "string", example: "kedota_care_vip" },
          status: { type: "string", enum: ["active", "expired", "cancelled"], example: "active" },
          payment_method: { type: "string", example: "qris" },
          base_price: { type: "integer", example: 399000 },
          tax_amount: { type: "integer", example: 43890 },
          total_amount: { type: "integer", example: 442890 },
          starts_at: { type: "string", format: "date", example: "2026-12-01" },
          valid_until: { type: "string", format: "date", example: "2027-01-30" },
          last_synced_cycle: { type: "integer", example: 1 },
          created_at: { type: "string", format: "date-time" }
        }
      },

      ActiveMembershipInfo: {
        type: "object",
        properties: {
          id: { type: "string", format: "uuid" },
          plan_code: { type: "string", example: "kedota_care_vip" },
          status: { type: "string", enum: ["active", "expired", "cancelled"] },
          payment_method: { type: "string", example: "qris" },
          base_price: { type: "integer", example: 399000 },
          tax_amount: { type: "integer", example: 43890 },
          total_amount: { type: "integer", example: 442890 },
          starts_at: { type: "string", format: "date" },
          valid_until: { type: "string", format: "date" },
          current_cycle: { type: "integer", example: 1 }
        }
      },

      MembershipSummary: {
        type: "object",
        description: "Payload ringkasan dari RPC `get_membership_summary` / `purchase_kedota_membership`.",
        properties: {
          is_active: { type: "boolean", example: true },
          member_name: { type: "string", example: "Budi Santoso" },
          profile_photo_url: { type: "string", format: "uri", nullable: true },
          saved_this_month: { type: "integer", example: 175000 },
          savings_progress_percent: { type: "integer", minimum: 0, maximum: 100, example: 44 },
          plan: { $ref: "#/components/schemas/MembershipPlan" },
          active_membership: {
            nullable: true,
            allOf: [{ $ref: "#/components/schemas/ActiveMembershipInfo" }]
          },
          benefits: {
            type: "array",
            items: { $ref: "#/components/schemas/RewardVoucherSummaryItem" }
          }
        }
      },

      RewardVoucherRow: {
        type: "object",
        description: "Baris tabel `public.reward_vouchers` (15 Kolom).",
        properties: {
          id: { type: "string", format: "uuid" },
          code: { type: "string", example: "KDTMBR_DISC15" },
          category: { type: "string", enum: ["therapy", "shipping", "membership"] },
          discount_percent: { type: "integer", minimum: 1, maximum: 100 },
          max_discount_amount: { type: "integer" },
          min_therapy_count: { type: "integer", default: 1 },
          max_therapy_count: { type: "integer", nullable: true },
          custom_label: { type: "string", nullable: true },
          points_cost: { type: "integer" },
          total_quota: { type: "integer" },
          valid_until: { type: "string", format: "date" },
          is_active: { type: "boolean", default: true },
          is_catalog_redeemable: { type: "boolean", default: true },
          requires_membership: { type: "boolean", default: false },
          created_at: { type: "string", format: "date-time" }
        }
      },

      UserVoucherRow: {
        type: "object",
        description: "Baris tabel `public.user_vouchers` (11 Kolom).",
        properties: {
          id: { type: "string", format: "uuid" },
          user_id: { type: "string", format: "uuid" },
          voucher_id: { type: "string", format: "uuid" },
          status: { type: "string", enum: ["active", "used", "expired"] },
          redeemed_points: { type: "integer" },
          used_appointment_id: { type: "string", format: "uuid", nullable: true },
          redeemed_at: { type: "string", format: "date-time" },
          used_at: { type: "string", format: "date-time", nullable: true },
          source: { type: "string", enum: ["starter", "reward", "membership"] },
          membership_id: { type: "string", format: "uuid", nullable: true },
          cycle_index: { type: "integer", default: 0 },
          batch_total: { type: "integer", default: 1 }
        }
      },

      RewardVoucherSummaryItem: {
        type: "object",
        description: "Item voucher pada katalog maupun `owned_vouchers` / `benefits`.",
        properties: {
          user_voucher_id: { type: "string", format: "uuid", nullable: true },
          id: { type: "string", format: "uuid", description: "Alias voucher_id pada item katalog" },
          voucher_id: { type: "string", format: "uuid" },
          code: { type: "string", example: "KDTMBR_DISC15" },
          category: { type: "string", enum: ["therapy", "shipping", "membership"] },
          discount_percent: { type: "integer" },
          max_discount_amount: { type: "integer" },
          min_therapy_count: { type: "integer" },
          max_therapy_count: { type: "integer", nullable: true },
          custom_label: { type: "string", nullable: true },
          requires_membership: { type: "boolean", default: false },
          points_cost: { type: "integer" },
          total_quota: { type: "integer", nullable: true },
          remaining_quota: { type: "integer", nullable: true },
          valid_until: { type: "string", format: "date" },
          status: { type: "string", enum: ["active", "used", "expired"] },
          source: { type: "string", enum: ["starter", "reward", "membership"] },
          used_count: { type: "integer" },
          total_count: { type: "integer" },
          remaining_count: { type: "integer" },
          redeemed_at: { type: "string", format: "date-time", nullable: true }
        }
      },

      RewardPointEvent: {
        type: "object",
        description: "Baris tabel `public.reward_point_events` (7 Kolom).",
        properties: {
          id: { type: "string", format: "uuid" },
          user_id: { type: "string", format: "uuid" },
          event_type: {
            type: "string",
            enum: ["welcome_bonus", "session_completed", "daily_task", "voucher_redeemed", "adjustment"]
          },
          reference_key: { type: "string", example: "task:2026-12-01:0" },
          points_delta: { type: "integer", example: 10 },
          description: { type: "string", nullable: true, example: "Daily independent exercise completed" },
          created_at: { type: "string", format: "date-time" }
        }
      },

      RewardSummary: {
        type: "object",
        description: "Payload ringkasan dari RPC `get_reward_summary`.",
        properties: {
          points_balance: { type: "integer", example: 120 },
          completed_sessions: { type: "integer", example: 3 },
          tier: { type: "string", enum: ["bronze", "silver", "gold", "platinum"], example: "silver" },
          next_tier: { type: "string", enum: ["bronze", "silver", "gold", "platinum"], example: "gold" },
          sessions_to_next_tier: { type: "integer", example: 2 },
          tier_valid_until: { type: "string", format: "date", example: "2027-01-10" },
          has_active_membership: { type: "boolean", example: true },
          catalog: {
            type: "array",
            items: { $ref: "#/components/schemas/RewardVoucherSummaryItem" }
          },
          owned_vouchers: {
            type: "array",
            items: { $ref: "#/components/schemas/RewardVoucherSummaryItem" }
          }
        }
      },

      ValidateReferralResponse: {
        type: "object",
        properties: {
          valid: { type: "boolean", example: true },
          code: { type: "string", example: "KDT-FRIEND123456" },
          discount_percent: { type: "integer", example: 10 },
          max_discount_amount: { type: "integer", example: 50000 },
          reason: { type: "string", nullable: true, example: "own_code" }
        }
      },

      ChatConversation: {
        type: "object",
        description: "Baris tabel `public.chat_conversations` (6 Kolom).",
        properties: {
          id: { type: "string", format: "uuid" },
          user_id: { type: "string", format: "uuid" },
          channel: { type: "string", enum: ["app"], default: "app" },
          status: { type: "string", enum: ["active", "handover", "closed"], default: "active" },
          created_at: { type: "string", format: "date-time" },
          last_message_at: { type: "string", format: "date-time" }
        }
      },

      ChatMessage: {
        type: "object",
        description: "Baris tabel `public.chat_messages` (9 Kolom).",
        properties: {
          id: { type: "integer", format: "int64" },
          conversation_id: { type: "string", format: "uuid" },
          user_id: { type: "string", format: "uuid" },
          role: { type: "string", enum: ["user", "assistant", "cs"] },
          content: { type: "string", maxLength: 4000, description: "Teks pesan. Balasan `assistant` untuk klien yang mengirim `format: wa` dapat berisi markup gaya WhatsApp." },
          client_message_id: { type: "string", format: "uuid", nullable: true },
          reply_to_id: { type: "integer", format: "int64", nullable: true },
          metadata: {
            type: "object",
            properties: {
              handover: { type: "boolean" },
              action: { $ref: "#/components/schemas/ChatAction" }
            }
          },
          created_at: { type: "string", format: "date-time" }
        }
      },

      // -----------------------------------------------------------------------
      // TABLE 11: OTP_CODES (10 COLUMNS - SERVICE ROLE ONLY)
      // -----------------------------------------------------------------------
      OtpCodeRecord: {
        type: "object",
        description: "Baris tabel `public.otp_codes` (10 Kolom, akses internal `service_role` only untuk `send-otp` & `verify-otp`).",
        properties: {
          id: { type: "string", format: "uuid" },
          phone: { type: "string", example: "+6281234567890" },
          channel: { type: "string", enum: ["whatsapp", "sms"], default: "whatsapp" },
          purpose: { type: "string", default: "login", example: "login" },
          code_hash: { type: "string", description: "SHA-256 hex digest dari phone:purpose:code" },
          attempts: { type: "integer", default: 0 },
          max_attempts: { type: "integer", default: 3 },
          expires_at: { type: "string", format: "date-time" },
          consumed_at: { type: "string", format: "date-time", nullable: true },
          created_at: { type: "string", format: "date-time" }
        }
      },

      // -----------------------------------------------------------------------
      // TABLE 12: PAYMENT_TRANSACTIONS (20 COLUMNS)
      // -----------------------------------------------------------------------
      PaymentTransaction: {
        type: "object",
        description: "Baris tabel `public.payment_transactions` (20 Kolom).",
        properties: {
          order_id: { type: "string", example: "KDT-1764700000000-AB12CD34" },
          user_id: { type: "string", format: "uuid" },
          reference_type: { type: "string", enum: ["appointment", "settlement", "membership"] },
          reference_id: { type: "string", nullable: true, example: "550e8400-e29b-41d4-a716-446655440000" },
          payment_method: { type: "string", example: "qris" },
          gross_amount: { type: "integer", format: "int64", example: 250000 },
          status: {
            type: "string",
            enum: ["pending", "settlement", "capture", "expire", "cancel", "deny", "refund", "failure"],
            default: "pending"
          },
          midtrans_transaction_id: { type: "string", nullable: true },
          payment_type: { type: "string", nullable: true, example: "qris" },
          qr_string: { type: "string", nullable: true },
          va_number: { type: "string", nullable: true },
          bank_code: { type: "string", nullable: true, example: "BCA" },
          deeplink_url: { type: "string", nullable: true },
          snap_token: { type: "string", nullable: true },
          snap_redirect_url: { type: "string", nullable: true },
          expired_at: { type: "string", format: "date-time", nullable: true },
          paid_at: { type: "string", format: "date-time", nullable: true },
          raw_notification: { type: "object", nullable: true },
          created_at: { type: "string", format: "date-time" },
          updated_at: { type: "string", format: "date-time" }
        }
      },

      EdgeSendOtpRequest: {
        type: "object",
        required: ["phone"],
        properties: {
          phone: { type: "string", example: "081234567890" },
          channel: { type: "string", enum: ["auto", "whatsapp", "sms"], default: "auto" },
          purpose: { type: "string", default: "login", example: "login" },
          digits: { type: "integer", enum: [4, 6], default: 4 }
        }
      },

      EdgeSendOtpResponse: {
        type: "object",
        properties: {
          sent: { type: "boolean", example: true },
          channel: { type: "string", enum: ["whatsapp", "sms"], example: "whatsapp" },
          fallback_used: { type: "boolean", example: false },
          expires_in: { type: "integer", example: 300 },
          demo: { type: "boolean", nullable: true }
        }
      },

      EdgeVerifyOtpRequest: {
        type: "object",
        required: ["phone", "code"],
        properties: {
          phone: { type: "string", example: "081234567890" },
          code: { type: "string", pattern: "^[0-9]{4,6}$", example: "1234" },
          purpose: { type: "string", default: "login", example: "login" }
        }
      },

      EdgeVerifyOtpResponse: {
        type: "object",
        properties: {
          verified: { type: "boolean", example: true },
          demo: { type: "boolean", nullable: true }
        }
      },

      MidtransCreateTransactionRequest: {
        type: "object",
        required: ["payment_method", "gross_amount"],
        properties: {
          reference_type: { type: "string", enum: ["appointment", "settlement", "membership"], default: "appointment" },
          reference_id: { type: "string", nullable: true, example: "550e8400-e29b-41d4-a716-446655440000" },
          payment_method: {
            type: "string",
            enum: ["qris", "gopay", "shopeepay", "bca", "bni", "bri", "permata", "mandiri", "ovo", "card"],
            example: "qris"
          },
          gross_amount: { type: "integer", minimum: 1, example: 250000 },
          customer_name: { type: "string", example: "Budi Santoso" },
          customer_email: { type: "string", format: "email", example: "budi@kedota.com" },
          customer_phone: { type: "string", example: "+6281234567890" },
          item_name: { type: "string", example: "Kedota Physiotherapy" }
        }
      },

      MidtransCreateTransactionResponse: {
        type: "object",
        properties: {
          order_id: { type: "string", example: "KDT-1764700000000-AB12CD34" },
          payment_type: { type: "string", example: "qris" },
          status: { type: "string", example: "pending" },
          qr_string: { type: "string", nullable: true },
          va_number: { type: "string", nullable: true },
          bank_code: { type: "string", nullable: true },
          deeplink_url: { type: "string", nullable: true },
          snap_token: { type: "string", nullable: true },
          snap_redirect_url: { type: "string", nullable: true },
          expired_at: { type: "string", format: "date-time", nullable: true }
        }
      },

      MidtransWebhookRequest: {
        type: "object",
        required: ["order_id", "status_code", "gross_amount", "signature_key"],
        properties: {
          order_id: { type: "string", example: "KDT-1764700000000-AB12CD34" },
          status_code: { type: "string", example: "200" },
          gross_amount: { type: "string", example: "250000.00" },
          signature_key: { type: "string", description: "SHA-512 hex dari order_id + status_code + gross_amount + ServerKey" },
          transaction_status: { type: "string", example: "settlement" },
          fraud_status: { type: "string", nullable: true, example: "accept" },
          transaction_id: { type: "string", nullable: true },
          payment_type: { type: "string", nullable: true, example: "qris" }
        }
      },

      MidtransStatusRequest: {
        type: "object",
        required: ["order_id"],
        properties: {
          order_id: { type: "string", example: "KDT-1764700000000-AB12CD34" }
        }
      },

      MidtransStatusResponse: {
        type: "object",
        properties: {
          order_id: { type: "string", example: "KDT-1764700000000-AB12CD34" },
          status: { type: "string", example: "settlement" },
          paid: { type: "boolean", example: true }
        }
      },

      ActivatePaidMembershipRpcRequest: {
        type: "object",
        required: ["p_user_id", "p_payment_method"],
        properties: {
          p_user_id: { type: "string", format: "uuid" },
          p_payment_method: { type: "string", example: "qris" },
          p_plan_code: { type: "string", default: "kedota_care_vip", example: "kedota_care_vip" }
        }
      }
    }
  }
};

// 1. Write swagger.json
const jsonPath = path.join(__dirname, 'swagger.json');
fs.writeFileSync(jsonPath, JSON.stringify(openApiSpec, null, 2), 'utf-8');
console.log(`Successfully generated ${jsonPath}`);

// 2. Write swagger.yaml using standard YAML stringify
const yamlPath = path.join(__dirname, 'swagger.yaml');
const yamlDoc = new YAML.Document(openApiSpec);
fs.writeFileSync(yamlPath, yamlDoc.toString(), 'utf-8');
console.log(`Successfully generated ${yamlPath}`);

// 3. Write interactive swagger-ui.html
const htmlPath = path.join(__dirname, 'swagger-ui.html');
const htmlContent = `<!DOCTYPE html>
<html lang="id">
<head>
  <meta charset="UTF-8">
  <title>Kedota Physiotherapy - Swagger API Docs</title>
  <link rel="stylesheet" type="text/css" href="https://unpkg.com/swagger-ui-dist@5.11.0/swagger-ui.css" />
  <link rel="icon" type="image/png" href="https://unpkg.com/swagger-ui-dist@5.11.0/favicon-32x32.png" sizes="32x32" />
  <style>
    html { box-sizing: border-box; overflow: -moz-scrollbars-vertical; overflow-y: scroll; }
    *, *:before, *:after { box-sizing: inherit; }
    body { margin: 0; background: #fafafa; font-family: sans-serif; }
    .top-header {
      background: #007F78;
      color: white;
      padding: 16px 24px;
      display: flex;
      align-items: center;
      justify-content: space-between;
      box-shadow: 0 2px 8px rgba(0,0,0,0.15);
    }
    .top-header h1 { margin: 0; font-size: 20px; font-weight: 600; }
    .top-header p { margin: 4px 0 0; font-size: 13px; opacity: 0.9; }
    .badge {
      background: #00A79D;
      padding: 6px 12px;
      border-radius: 16px;
      font-size: 12px;
      font-weight: 600;
    }
    #swagger-ui { max-width: 1280px; margin: 0 auto; padding: 20px; }
  </style>
</head>
<body>
  <div class="top-header">
    <div>
      <h1>Kedota Physiotherapy App - API Specification</h1>
      <p>Dokumentasi Swagger Lengkap: Semua Screen, GET/POST/PATCH/DELETE, dan Seluruh Kolom Database</p>
    </div>
    <div class="badge">OpenAPI 3.0.3</div>
  </div>
  <div id="swagger-ui"></div>
  <script src="https://unpkg.com/swagger-ui-dist@5.11.0/swagger-ui-bundle.js"></script>
  <script src="https://unpkg.com/swagger-ui-dist@5.11.0/swagger-ui-standalone-preset.js"></script>
  <script>
    window.onload = function() {
      const spec = ${JSON.stringify(openApiSpec)};
      window.ui = SwaggerUIBundle({
        spec: spec,
        dom_id: '#swagger-ui',
        deepLinking: true,
        presets: [
          SwaggerUIBundle.presets.apis,
          SwaggerUIStandalonePreset
        ],
        plugins: [
          SwaggerUIBundle.plugins.DownloadUrl
        ],
        layout: "BaseLayout",
        defaultModelsExpandDepth: 2,
        defaultModelExpandDepth: 2,
        docExpansion: "list"
      });
    };
  </script>
</body>
</html>
`;

fs.writeFileSync(htmlPath, htmlContent, 'utf-8');
console.log(`Successfully generated ${htmlPath}`);
