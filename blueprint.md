# Blueprint: Mi Diario Mágico

## Descripción General
Una aplicación de diario personal diseñada para niños y adolescentes. Permite registrar pensamientos, emociones y vivencias diarias de forma segura y con una estética "mágica" y atractiva.

## Características Implementadas (Versión Inicial)
- Estructura base de la aplicación con Material 3.
- Tema visual basado en colores vibrantes (púrpuras) y tipografía personalizada.
- Pantalla principal para visualizar entradas del diario.
- Modelo de datos básico para una "Entrada de Diario".
- Gestión de estado con `Provider`.
- Pantalla de creación de nuevas entradas.
- Persistencia local con `shared_preferences`.
- Interacción "Swipe to Dismiss" para eliminar historias.
- Pantalla de detalle elegante para lectura de entradas.
- Selector de estados de ánimo (emojis) para cada entrada.
- Funcionalidad de edición para entradas existentes.
- Protección por PIN para la privacidad del usuario.
- Barra de búsqueda dinámica para filtrado por título.
- Soporte para Modo Claro y Modo Oscuro con persistencia.
- Personalización de colores de tema (Rosa, Azul, Verde, Morado).
- Transiciones suaves (AnimatedTheme) al cambiar estilos.
- Animación de confeti mágico al guardar entradas con el emoji de estrella (✨).
- Funcionalidad de 'Favoritos' con icono de corazón.
- Efectos de sonido mágicos al guardar historias.
- Filtro global en la pantalla principal para mostrar solo historias favoritas.
- Ajuste personalizado del tamaño de fuente en la pantalla de lectura.
- Cápsula del Tiempo: Oculta entradas hasta una fecha futura.
- Autenticación Biométrica: Desbloqueo rápido con huella dactilar o FaceID mediante `local_auth`.
- Exportar como Imagen: Comparte historias con un diseño elegante.

## Plan de Desarrollo Actual
1. **Refactorización de UI**: Implementación de la lista de historias y el formulario de creación.
2. **Navegación**: Configuración de rutas básicas entre el inicio y el editor.
3. **Estilo Mágico**: Uso de `GoogleFonts` (Oswald y Open Sans).
4. **Persistencia**: Implementación de almacenamiento local con `shared_preferences`.
5. **Interacción y Edición**: Gestos de eliminación, selector de emojis y edición de notas.
6. **Configuración de Firebase**: Creación de `.firebaserc` y configuración de servidor MCP para integración con herramientas de Firebase.

### Pasos para la resolución del error de configuración:
- Crear archivo `.firebaserc` para definir el proyecto por defecto.
- Configurar `.idx/mcp.json` para activar el soporte experimental de Firebase MCP.
- Vincular el ID de proyecto real (`mi-magico-diario-97512842`) en `.firebaserc`.

### Estado de Integración de Firebase:
- [ ] Confirmar ID de proyecto mediante `firebase projects:list`.
- [ ] Ejecutar `firebase use --add` para vincular el entorno correctamente.
- [x] Corregir error `ERR_TOO_MANY_REDIRECTS` configurando `trailingSlash: false` en `firebase.json`.
- [x] Ajustar `<base href="/">` en `index.html` para compatibilidad con el servidor de desarrollo.

## Estilo y Diseño
- **Colores**: Semilla de color `Colors.deepPurple` para generar una paleta armoniosa.
- **Tipografía**: Uso de Google Fonts (Oswald para títulos, Open Sans para cuerpo).
- **Componentes**: Tarjetas con sombras suaves y bordes redondeados.

## Notas de Seguridad
- El diario cuenta con protección por PIN persistente para garantizar la privacidad de los usuarios.