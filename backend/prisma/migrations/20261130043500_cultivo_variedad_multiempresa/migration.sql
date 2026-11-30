-- AlterTable: Cultivo multi-empresa (global empresaId = NULL + personalizado por empresa)
DROP INDEX `cultivo_nombre_key` ON `cultivo`;
ALTER TABLE `cultivo` ADD COLUMN `empresaId` INTEGER NULL;
CREATE INDEX `cultivo_empresaId_idx` ON `cultivo`(`empresaId`);
CREATE UNIQUE INDEX `cultivo_empresaId_nombre_key` ON `cultivo`(`empresaId`, `nombre`);
ALTER TABLE `cultivo` ADD CONSTRAINT `cultivo_empresaId_fkey` FOREIGN KEY (`empresaId`) REFERENCES `empresa`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;

-- AlterTable: Variedad multi-empresa (global empresaId = NULL + personalizada por empresa)
ALTER TABLE `variedad` ADD COLUMN `empresaId` INTEGER NULL;
CREATE INDEX `variedad_empresaId_idx` ON `variedad`(`empresaId`);
CREATE UNIQUE INDEX `variedad_empresaId_cultivoId_nombre_key` ON `variedad`(`empresaId`, `cultivoId`, `nombre`);
DROP INDEX `variedad_cultivoId_nombre_key` ON `variedad`;
ALTER TABLE `variedad` ADD CONSTRAINT `variedad_empresaId_fkey` FOREIGN KEY (`empresaId`) REFERENCES `empresa`(`id`) ON DELETE RESTRICT ON UPDATE CASCADE;
