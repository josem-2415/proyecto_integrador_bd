# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Users
Profesor/evaluador del taller de Bases de Datos que revisa la demo. Inicia sesión con distintos perfiles (lector, bibliotecario, administrador, auditor) para comprobar que cada rol solo ve y ejecuta lo suyo.

## Product Purpose
Sistema de biblioteca universitaria (Grupo 80) que demuestra control de acceso por roles en PostgreSQL (RBAC) detrás de una API REST en Express. El éxito es que la separación de roles y las operaciones (préstamo, devolución, altas y bajas, reportes de auditoría) se vean claras y funcionen en vivo.

## Operating Context
Se presenta como demo del taller. La interfaz es un único `node/proyecto/public/index.html` servido por Express; la documentación OpenAPI está en `/docs`.

## Capabilities and Constraints
- Pestañas por rol: Catálogo (todos), Mis Préstamos (lector), Préstamos y Devoluciones + Gestionar Libros y Lectores (bibliotecario), Administración de Cuentas (administrador), Reportes de Auditoría (auditor).
- Las etiquetas técnicas (`g80_lector`, `CALL registrar_prestamo(...)`, `prestamos_de(id)`, `g80_autenticador`) deben seguir visibles: son parte de lo que se evalúa.
- Mantener Tailwind por CDN y un solo index.html, sin herramientas de build.
- Los `id`, manejadores (`onclick`, `onsubmit`) y la lógica JS existentes no cambian al rediseñar.

## Evidence on Hand
Datos reales vienen de la base (`04_datos_semilla`). Las maquetas usan filas de ejemplo; no inventar métricas ni cifras en la app real.

## Product Principles
- El rol activo y lo que permite debe leerse de un vistazo.
- Lo técnico se muestra como evidencia, no se esconde.
- Rapidez de operación sobre ornamento.
