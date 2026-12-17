import 'dotenv/config';
import * as bcrypt from 'bcryptjs';
import { createPgAdapter } from '../src/database/prisma/pg-adapter';
import { PrismaClient } from '../src/generated/client';

/**
 * Membuat / memperbarui akun Superadmin TANPA menghapus data lain.
 * Pakai: npm run superadmin:create
 * Opsional: SUPERADMIN_EMAIL, SUPERADMIN_PASSWORD, SUPERADMIN_NAME
 */
async function main() {
  const prisma = new PrismaClient({ adapter: createPgAdapter() });
  const email = (process.env.SUPERADMIN_EMAIL ?? 'superadmin@gymfit.com').toLowerCase();
  const password = process.env.SUPERADMIN_PASSWORD ?? 'password123';
  const name = process.env.SUPERADMIN_NAME ?? 'Super Admin';
  const passwordHash = await bcrypt.hash(password, 10);

  const existing = await prisma.user.findUnique({ where: { email } });
  if (existing && existing.role !== 'SUPERADMIN') {
    throw new Error(`Email ${email} sudah dipakai akun ${existing.role}. Pakai SUPERADMIN_EMAIL lain.`);
  }
  await prisma.user.upsert({
    where: { email },
    update: { passwordHash, name },
    create: { email, name, passwordHash, role: 'SUPERADMIN', phone: '081200000000' },
  });
  console.log(`Superadmin siap: ${email} / ${password}`);
  await prisma.$disconnect();
}

main().catch((e) => {
  console.error(e.message ?? e);
  process.exit(1);
});
