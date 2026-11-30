-- AlterTable
ALTER TABLE `password_reset_token`
  ADD COLUMN `intentosFallidos` INTEGER NOT NULL DEFAULT 0,
  ADD COLUMN `verificadoEn` DATETIME(3) NULL;
