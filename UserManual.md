# Manual de usuario de CourSEVEN

Este manual explica cómo utilizar las funciones actuales del sistema **CourSEVEN** tanto para docentes como para estudiantes.  Está organizado por roles y describe paso a paso el flujo de trabajo habitual en la plataforma.

## Introducción

CourSEVEN es una plataforma de aprendizaje que permite crear y gestionar cursos, definir espacios temáticos, publicar lecciones y tareas, formar grupos y fomentar la **co‑evaluación** entre estudiantes.  Se accede mediante credenciales personales (correo electrónico o nombre de usuario) y, dependiendo del rol, se mostrarán diferentes opciones en el menú principal.

## Acceso y autenticación

1. **Registro** (nuevo usuario):
   - En la pantalla inicial, pulsa **«Registrar»** para abrir el formulario de registro.
   - Introduce un correo electrónico válido, nombre de usuario (sin espacios), nombres y apellidos, y una contraseña segura.
   - El sistema valida en tiempo real la disponibilidad de correo y nombre de usuario.  Si están en uso, aparecerá un mensaje.
   - Tras enviar el formulario recibirás un código de verificación por correo.  Ingresa dicho código en la página de verificación para activar tu cuenta.
2. **Inicio de sesión**:
   - Selecciona **«Iniciar sesión»** en la pantalla inicial.
   - Puedes usar tu correo electrónico o nombre de usuario junto con tu contraseña.
   - Marca «Mantener sesión iniciada» si deseas recordar tu usuario en el dispositivo.  Se guardará de forma segura y podrás cerrar sesión cuando lo prefieras desde el menú de ajustes.
3. **Recuperación de contraseña**:
   - Desde la pantalla de inicio de sesión, pulsa **«¿Olvidaste tu contraseña?»**.
   - Escribe tu correo electrónico.  Recibirás un enlace de restablecimiento; al acceder al enlace podrás crear una nueva contraseña.

## Funciones para docentes

### Crear y administrar cursos

1. En el panel principal (Home) selecciona la pestaña **Mis cursos**.
2. Pulsa el botón **«Crear curso»** y completa el formulario:
   - **Nombre del curso**: título que verán los estudiantes (mínimo 3 caracteres).
   - **Descripción**: explica de qué trata el curso.
3. Confirma con **«Crear curso»**; el sistema generará un **código de inscripción** único.  Este código es necesario para que los estudiantes se matriculen, así que compártelo cuando estés listo para iniciar.
4. Desde la lista de cursos puedes:
   - **Activar/Inactivar** un curso: desactiva temporalmente el curso para que deje de estar visible a los estudiantes.  Al reactivarlo se restablecerá su acceso.
   - **Acceder al detalle** tocando sobre el curso para gestionar espacios, ver estadísticas de inscritos o modificar su descripción.

### Espacios de aprendizaje (Learning Spaces)

1. Dentro de un curso, selecciona **«Crear espacio de aprendizaje»** para añadir un nuevo módulo o unidad.
2. Asigna nombre, descripción, posición (orden en el curso) y peso (porcentaje de la nota final del curso).  El modo de ponderación puede ser:
   - **Automático** (por defecto): distribuye equitativamente el peso entre todos los espacios.
   - **Manual**: ajusta manualmente el peso de cada espacio; asegúrate de que la suma total sea 100 %.
3. Puedes **reordenar** los espacios arrastrándolos en la lista y **editar** su información en cualquier momento.  Si eliminas un espacio, también se eliminarán sus lecciones y tareas asociadas.

### Lecciones y bloques de contenido

1. Dentro de un espacio, selecciona **«Crear lección»** para añadir un nuevo tema.
2. Introduce el título y una descripción breve.  Tras crearla podrás agregarle contenido.
3. En la página de la lección utiliza los botones **«Agregar texto»**, **«Agregar PDF»** o **«Agregar video»** para crear bloques de contenido.  Para el texto se abre un editor de Markdown con vista previa.
4. Los bloques se pueden **mover** (mantén presionado el icono de arrastre) y **eliminar** o **editar** su contenido mediante los menús correspondientes.

### Tareas (Tasks)

1. Dentro de un espacio, pulsa **«Crear tarea»** y completa los campos:
   - **Título y descripción**: descripción de la actividad a realizar.
   - **Tipo**: selecciona *Individual* si cada estudiante debe enviar su propia entrega, o *Grupal* si la entrega es por equipo.
   - **Peso**: porcentaje de contribución a la nota del espacio.
   - **Fecha de entrega**: opcional; después de esta fecha la tarea se marcará como vencida.
   - **Evaluación docente (%)** y **Evaluación entre pares (%)**: especifica cómo se repartirá la nota entre la calificación del docente y la de los compañeros.  La suma debe ser 100 %.
   - **Activar co‑evaluación**: si asignas un porcentaje mayor a 0 % en evaluación entre pares, la aplicación permitirá que los estudiantes califiquen a sus compañeros mediante una rúbrica.
2. Tras crear la tarea podrás:
   - **Modificar su peso o ratios** en el panel de edición.
   - **Reordenarla** dentro del espacio arrastrando en la lista.
   - **Activar/inactivar** la tarea.  Una tarea inactiva no se muestra a los estudiantes.

### Grupos de trabajo

1. Para tareas grupales, accede a la sección **Grupos** dentro del espacio.
2. Pulsa **«Crear grupo»** y define el nombre, descripción y número máximo de integrantes.
3. Desde la lista de grupos puedes ver cuántos estudiantes hay en cada uno.  Los docentes no se asignan automáticamente; simplemente gestionan la configuración.
4. Los grupos se utilizan para agrupar entregas grupales y para asignar co‑evaluadores de manera equitativa.

### Calificar tareas y revisar co‑evaluaciones

1. Selecciona una tarea y pulsa **«Entregas»** para acceder a la lista de entregas de estudiantes o grupos.
2. Abre una entrega para ver el contenido enviado.  Allí podrás:
   - **Añadir calificación docente**: escribe una nota numérica de acuerdo con tu rúbrica interna (por ejemplo, 0–5).
   - **Añadir retroalimentación**: comentario con orientaciones para mejorar.
   - **Ver co‑evaluaciones recibidas**: para tareas con co‑evaluación se listan las evaluaciones hechas por los compañeros.  El sistema calcula la nota de pares en función de la rúbrica y muestra un promedio.
3. CourSEVEN combina automáticamente la calificación docente y la de pares según los porcentajes definidos en la tarea para generar la **nota final** del estudiante.

### Estadísticas y notas

1. Desde el menú principal accede a **Dashboard de notas (Docente)** para ver estadísticas globales de tus cursos:
   - Promedios de notas por tarea y por estudiante.
   - Listado de tareas con mayor número de entregas o con bajo desempeño.
   - Identificación de estudiantes que necesitan atención (por ejemplo, con notas por debajo de cierto umbral).
2. Puedes exportar o revisar individualmente las notas de un estudiante accediendo a la entrega específica.

## Funciones para estudiantes

### Unirse a un curso

1. Desde la página **Mis cursos** pulsa **«Unirme a un curso»**.
2. Introduce el **código de inscripción** proporcionado por tu docente (por ejemplo `ABC123`).  Comprueba que el código tenga al menos 4 caracteres.
3. Si el código es válido y el curso está activo, quedarás inscrito inmediatamente.  Si estabas suspendido, se reactivará tu inscripción y podrás volver a acceder al contenido.

### Explorar espacios, lecciones y tareas

1. Al entrar en un curso se muestran los **espacios de aprendizaje** ordenados por su posición y peso.  Cada tarjeta indica cuántas lecciones y tareas contiene.
2. Entra en un espacio para ver:
   - **Lecciones**: lee el contenido, descargando los PDF o reproduciendo los vídeos incluidos.
   - **Tareas**: consulta la descripción de la actividad, su peso en la nota, la fecha límite y si requiere co‑evaluación.

### Gestionar grupos

1. Para tareas grupales deberás unirte a un grupo.  Desde el detalle del espacio abre **Grupos**.
2. Selecciona un grupo con cupo disponible (mostrado por el contador) y pulsa **«Unirme»**.  Si deseas abandonar el grupo, entra en él y selecciona **«Salir del grupo»**.
3. Algunos docentes podrían asignarte a un grupo automáticamente o limitar los cambios después de la fecha límite.

### Enviar una tarea

1. En la vista de la tarea pulsa **«Crear entrega»**.  Si es grupal, los integrantes del grupo compartirán la misma entrega.
2. Se abrirá el **editor de entrega**:
   - Añade bloques de contenido de tipo texto (redacta tu respuesta en Markdown), PDF o vídeo.
   - Puedes mover, editar o eliminar bloques hasta que estés satisfecho.
   - La entrega se guarda automáticamente como **borrador** mientras trabajas.  Si otro integrante del grupo está editando, verás un indicador de bloqueo y su nombre.
3. Cuando estés listo, pulsa **«Enviar»**.  Una vez enviada la entrega ya no podrás modificarla, a menos que el docente la desbloquee.

### Realizar co‑evaluaciones

1. Si una tarea tiene co‑evaluación activada, al enviar tu propia entrega se generarán asignaciones de pares.  Recibirás una notificación indicando cuántas evaluaciones debes realizar.
2. Abre la tarea y selecciona **«Evaluar compañeros»** para iniciar el asistente de co‑evaluación.  El asistente te guiará por cada criterio de la rúbrica:
   - Para cada criterio (por ejemplo, comprensión de la tarea, calidad del contenido, colaboración, etc.) selecciona un puntaje de 2 a 5 según las descripciones proporcionadas.
   - Escribe un **comentario de fortalezas** y un **comentario de oportunidades de mejora** para proporcionar retroalimentación constructiva.
3. Antes de enviar la evaluación, CourSEVEN ejecuta una verificación automática mediante IA para asegurarse de que tu feedback sea respetuoso y coherente.  Si la evaluación se marca como no válida, revisa tus comentarios y ajusta el tono.
4. Envía la co‑evaluación.  Tu compañero verá la retroalimentación de manera anónima (no se muestra el nombre del evaluador).  Si no completas la co‑evaluación antes de la fecha límite, podrías recibir penalización según la política del curso.

### Revisar tus notas

1. Desde el menú principal accede a **Dashboard de notas**.  Verás un resumen general:
   - **Promedio general** de todas las tareas.
   - Tareas evaluadas únicamente por el docente y tareas con co‑evaluación.
   - Indicadores de desempeño (por ejemplo, tareas vencidas o que necesitan atención).
2. Selecciona una tarea para ver:
   - **Nota docente** y comentarios del profesor.
   - **Nota de pares** calculada a partir de las co‑evaluaciones.
   - **Nota final** resultante de combinar ambos porcentajes.  Las componentes se muestran por separado para que comprendas cómo se obtuvo la nota total.

### Notificaciones y ajustes

1. Pulsa el icono de campana en la parte superior para abrir **Notificaciones**.  Aquí se muestran avisos de nuevas tareas, mensajes del docente, asignaciones de co‑evaluación o resultados de notas.
2. En la sección **Ajustes** puedes:
   - Cambiar entre tema **claro** y **oscuro**.
   - Ver tu perfil y cerrar sesión en el dispositivo.
   - Acceder a la página de **Acerca de** para consultar la versión de la aplicación y créditos del proyecto.

## Consejos para sacar el máximo provecho

- Lee detenidamente las descripciones de las tareas y las rúbricas de evaluación.  Entender los criterios te ayudará a entregar trabajos de mejor calidad y a realizar co‑evaluaciones más útiles.
- Participa activamente en los grupos: distribuye las tareas equitativamente, comunica tus ideas con respeto y cumple los tiempos acordados.
- Cuando redactes comentarios de co‑evaluación, sé específico: menciona aspectos concretos que te gustaron y sugiere oportunidades de mejora.  Evita calificativos vagos o negativos.
- Utiliza el editor de Markdown para estructurar tu contenido con títulos, listas y enlaces.  Una presentación ordenada facilita la lectura y comprensión.
- Consulta regularmente el dashboard de notas y las notificaciones para mantenerte al día con tus progresos y pendientes.

---

**CourSEVEN** busca fomentar la responsabilidad y la autogestión en los estudiantes mediante la co‑evaluación y la participación activa en su propio proceso de aprendizaje.  Esperamos que esta guía te ayude a sacar el máximo partido de la plataforma.  Para cualquier sugerencia o reporte de problemas, contacta al equipo de desarrollo a través de los canales oficiales de la Universidad del Norte.