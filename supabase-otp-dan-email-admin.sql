-- =====================================================================
-- GymFit: jalankan di Supabase > SQL Editor (New query > Run)
-- =====================================================================

-- ---------------------------------------------------------------------
-- BAGIAN 1 (WAJIB): tabel verifikasi email untuk OTP daftar gym
-- Aman dijalankan sekali. Kalau muncul "already exists", berarti sudah ada.
-- ---------------------------------------------------------------------
CREATE TABLE "EmailVerification" (
    "email" TEXT NOT NULL,
    "otpHash" TEXT,
    "tokenHash" TEXT,
    "expiresAt" TIMESTAMP(3) NOT NULL,
    "attempts" INTEGER NOT NULL DEFAULT 0,
    "sentCount" INTEGER NOT NULL DEFAULT 1,
    "windowStart" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "sentAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "EmailVerification_pkey" PRIMARY KEY ("email")
);

-- ---------------------------------------------------------------------
-- BAGIAN 2 (OPSIONAL, untuk demo): email asli untuk admin tiap cabang
--
-- Data awal hanya punya: superadmin@gymfit.com dan admin@gymfit.com
-- (admin cabang Sudirman). Cabang Boulevard dan Pasteur BELUM punya admin.
--
-- 1) Ganti semua tulisan GANTI_... dengan email aktif kamu (huruf kecil semua).
-- 2) Tiap akun butuh email yang berbeda. Kalau cuma punya satu Gmail, pakai
--    trik plus: namamu+sudirman@gmail.com, namamu+boulevard@gmail.com,
--    namamu+pasteur@gmail.com  -> semuanya masuk ke satu inbox yang sama.
-- 3) Jalankan berurutan (A dulu, baru B).
-- ---------------------------------------------------------------------

-- A. Buat admin untuk Boulevard dan Pasteur (password disalin dari admin@gymfit.com)
INSERT INTO "User" (id, name, email, "passwordHash", role, "managedGymId")
SELECT 'adm_boulevard_' || substr(md5(random()::text), 1, 12),
       'Admin GymFit Boulevard', 'GANTI_boulevard@gmail.com', u."passwordHash", 'ADMIN', g.id
FROM "User" u, "Gym" g
WHERE u.email = 'admin@gymfit.com' AND g.name LIKE 'GymFit Boulevard%';

INSERT INTO "User" (id, name, email, "passwordHash", role, "managedGymId")
SELECT 'adm_pasteur_' || substr(md5(random()::text), 1, 12),
       'Admin GymFit Pasteur', 'GANTI_pasteur@gmail.com', u."passwordHash", 'ADMIN', g.id
FROM "User" u, "Gym" g
WHERE u.email = 'admin@gymfit.com' AND g.name LIKE 'GymFit Pasteur%';

-- B. Ganti email admin Sudirman dan superadmin
UPDATE "User" SET email = 'GANTI_sudirman@gmail.com'   WHERE email = 'admin@gymfit.com';
UPDATE "User" SET email = 'GANTI_superadmin@gmail.com' WHERE email = 'superadmin@gymfit.com';

-- Cek hasilnya:
SELECT u.email, u.role, g.name AS cabang
FROM "User" u LEFT JOIN "Gym" g ON g.id = u."managedGymId"
WHERE u.role IN ('ADMIN', 'SUPERADMIN')
ORDER BY u.role, g.name;
