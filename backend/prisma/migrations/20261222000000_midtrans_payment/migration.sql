-- Pembayaran membership via Midtrans Snap
ALTER TABLE "GymMembership"
  ADD COLUMN "orderId" TEXT,
  ADD COLUMN "redirectUrl" TEXT,
  ADD COLUMN "paidAt" TIMESTAMP(3);

CREATE UNIQUE INDEX "GymMembership_orderId_key" ON "GymMembership"("orderId");
