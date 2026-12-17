-- Isi No. WhatsApp untuk akun PT yang nomornya masih kosong
-- (dipakai tombol "Chat via WhatsApp" di detail trainer).
UPDATE "User"
SET "phone" = '081215320840'
WHERE "role" = 'TRAINER'
  AND ("phone" IS NULL OR TRIM("phone") = '');
