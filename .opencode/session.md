# Sesión de trabajo

## Proyecto
Mi Diario Mágico — Aplicación Flutter de diario personal para niños/adolescentes.

## Última sesión (30 May 2026)

### Completado
- Sincronización en la nube con Firebase:
  - Añadidos `_syncToCloud()` y `_loadFromCloud()` en `DiaryProvider`
  - Llamadas a `_syncToCloud()` en: `addEntry`, `toggleDraft`, `updateEntry`, `toggleFavorite`
  - `_firestoreService.deleteEntry()` en `deleteEntry`
  - `AuthGate` escucha `FirebaseAuth.authStateChanges()` y carga datos al iniciar sesión
- **Login/Registro**: Nueva `AuthScreen` con email/contraseña
- **Barra de filtro por emoji** en la pantalla principal
- **Indicador de sincronización**: spinner en AppBar + banner "Sincronizado con la nube"
- **Estadísticas**: Nueva `StatsScreen` con conteos, racha, nivel, distribución de estados de ánimo, y logros
- **Fotos**: Soporte para adjuntar imágenes desde galería (subida a Firebase Storage)
- **Exportar/Compartir**: Menú para compartir el diario como texto
- **Gamificación**: 10 logros desbloqueables con XP, persistencia
- **Notificaciones**: Recordatorio diario configurable con hora
- **Cierre de sesión** desde el menú

### Pendiente / Ideas futuras
- Manejar conflictos entre datos locales y en la nube (merge)
- Sincronización en segundo plano
- Búsqueda por texto completo más avanzada
- Más opciones de personalización (fondos, temas)
