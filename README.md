# Documentación del sistema CourSEVEN

CourSEVEN es una aplicación móvil desarrollada en Flutter como proyecto final del programa de **Ingeniería de Sistemas y Computación** de la Universidad del Norte.  El objetivo principal es ofrecer una plataforma de gestión del aprendizaje (LMS) que integre un **modelo pedagógico con evaluación por pares**, permitiendo que los estudiantes asuman un rol activo en la valoración del trabajo de sus compañeros y, al hacerlo, aprendan a autoevaluarse.  Esta documentación técnica describe la estructura interna de la aplicación, sus modelos de datos y los elementos más destacados de su arquitectura.

## Arquitectura general

El proyecto sigue un enfoque inspirado en la *Clean Architecture*, separando claramente la capa de presentación de la lógica de negocio y del acceso a datos.  Esta separación favorece la mantenibilidad y la posibilidad de evolución del sistema.

- **Capa de presentación**: Se encuentra en `lib/presentation`.  Contiene las páginas de la interfaz de usuario, widgets reutilizables y proveedores de estado basados en **Riverpod**.  La navegación se gestiona con **GetX** (`GetMaterialApp`), y la aplicación soporta tema claro/oscuro mediante un proveedor de tema (`themeProvider`).
- **Capa de dominio**: En `lib/domain` se definen los **modelos de datos**, los **repositorios** (interfaces de acceso a datos) y los **casos de uso** (use cases) que encapsulan la lógica de negocio.  Cada caso de uso recibe un repositorio y una función para obtener el token de acceso; de esta manera se aíslan los detalles de la infraestructura.
- **Capa de servicios/datos**: La carpeta `lib/core` contiene servicios de bajo nivel.  El **RobleService** gestiona las peticiones HTTP contra el API Roble (base de datos e identidad) y abstrae la autenticación.  El **RobleCrudRepository** implementa operaciones genéricas (crear, leer, actualizar, borrar) sobre tablas de Roble y es extendido por repositorios concretos (por ejemplo `CourseRepository`).  `AiService` conecta con un modelo de IA para moderar las co‑evaluaciones, validando que los comentarios sean respetuosos y consistentes.
- **Gestión de estado**: Se usa **flutter_riverpod**.  Cada entidad (cursos, espacios de aprendizaje, tareas, etc.) dispone de un *StateNotifier* que mantiene la lista de elementos, un indicador de carga y posibles errores.  Estos notifiers exponen métodos asíncronos que invocan casos de uso para cargar, crear o actualizar datos.
- **Configuración**: Variables sensibles como claves API o URL de Roble se cargan desde un archivo `.env` mediante `flutter_dotenv`.  Los tokens de sesión se almacenan de forma segura con `flutter_secure_storage`.

El siguiente diagrama ofrece una visión conceptual de las capas y su interacción:

![Diagrama de arquitectura](architecture.png)

## Modelo de datos

La capa de dominio define las clases que representan las entidades fundamentales del sistema.  Cada modelo incluye atributos, constructores para conversión JSON y métodos de utilidad (`copyWith`).  A continuación se resume cada entidad y sus relaciones principales.

| Entidad | Atributos clave | Relaciones |
|---|---|---|
| **User** | `id`, `email`, `firstName`, `lastName`, `username`, `createdAt`, `isActive` | Un usuario puede ser **docente** (crea cursos) o **estudiante** (se inscribe en cursos).  Se usa en muchas tablas como referencia de creador o evaluador. |
| **Course** | Identificador, `name`, `description`, `joinCode` (código de invitación), `teacherId`, `weightingMode` | Un curso pertenece a un docente.  Tiene uno o varios *LearningSpace* y puede estar activo o inactivo.  `weightingMode` permite que el peso de los espacios sea automático (distribución uniforme) o manual. |
| **Enrollment** | `id`, `studentId`, `courseId`, `enrolledAt`, `isActive`, `status` | Representa la inscripción de un estudiante a un curso.  Incluye el estado `active/suspended`, lo que permite suspender temporalmente a un estudiante. |
| **LearningSpace** | `id`, `courseId`, `name`, `description`, `position`, `weight`, `weightingMode`, `createdAt`, `lessonsCount`, `tasksCount` | Segmento temático dentro de un curso.  Tiene un peso numérico que determina su contribución a la nota final.  El modo de ponderación puede ser automático o manual. |
| **Lesson** | `id`, `learningSpaceId`, `title`, `description`, `position`, `createdAt` | Representa una lección dentro de un *LearningSpace* y contiene contenido a través de *ContentBlock*. |
| **ContentBlock** | `id`, `ownerType` (`lesson` o `submission`), `ownerId`, `type` (por ejemplo `text`, `pdf`, `video`), `position`, `data` | Permite almacenar distintos tipos de contenido.  Para bloques de texto, el campo `data` contiene Markdown normalizado. |
| **LearningSpaceGroup** | `id`, `learningSpaceId`, `name`, `description`, `maxMembers`, `createdBy`, `createdAt`, `isActive` | Grupo de trabajo para tareas de tipo grupal.  El campo `maxMembers` define la capacidad máxima. |
| **LearningSpaceGroupMembership** | `id`, `groupId`, `studentId`, `joinedAt`, `isActive` | Inscripción de un estudiante en un grupo específico.  Se puede activar o desactivar para permitir que un estudiante abandone un grupo. |
| **Task** | `id`, `learningSpaceId`, `title`, `description`, `position`, `type` (individual o group), `weight`, `dueDate`, `teacherRatio`, `peerRatio`, `createdBy`, `createdAt`, `isActive` | Una tarea puede ser individual o grupal.  Los campos `teacherRatio` y `peerRatio` determinan el porcentaje de la nota asignado por el docente y por la co‑evaluación.  Los getters calculan si la tarea está vencida (`isOverdue`), si requiere revisión por pares (`requiresPeerReview`) y si las proporciones suman 100 %. |
| **TaskSubmission** | `id`, `taskId`, `studentId`/`groupId`, `status` (`draft/submitted/graded`), `submittedAt`, `isEditing`, `whoIsEditing`, `teacherGrade`, `teacherFeedback`, `createdAt`, `isActive` | Representa la entrega de una tarea por un estudiante o grupo.  Incluye un mecanismo de bloqueo (`isEditing` y `whoIsEditing`) para evitar conflictos en ediciones colaborativas. |
| **TaskPeerReview** | `id`, `taskId`, `submissionId`, `reviewerId`, `targetStudentId`, `rubric` | Almacena una co‑evaluación realizada por un estudiante sobre la entrega de un compañero.  La rúbrica se compone de criterios ponderados, cada uno con puntuación y comentarios.  Existe otra rúbrica de coevaluación grupal en `core/config/peer_review_rubric.dart`. |
| **TaskStudentGrade** | `id`, `taskId`, `studentId`, `submissionId`, `teacherComponent`, `peerComponent`, `finalGrade`, `calculatedAt` | Resultado numérico de la entrega para un estudiante.  Calcula la relación entre las componentes del docente y de los pares (`teacherRatio()` y `peerRatio()`). |

### Rúbricas de co‑evaluación

Las co‑evaluaciones se basan en rúbricas con criterios definidos y ponderaciones.  Existen dos configuraciones: una rúbrica **detallada** con criterios como comprensión de la tarea, calidad del contenido, responsabilidad, colaboración, autorregulación, comunicación y ciudadanía, y una rúbrica **breve** para co‑evaluaciones grupales que evalúa puntualidad, contribuciones, compromiso y actitud.  Cada criterio tiene una escala de 2 a 5 puntos con descripciones cualitativas para guiar al evaluador.  El cálculo de la nota ponderada se realiza en la clase `PeerReviewRubric`, normalizando cada peso y sumando las puntuaciones.

## Casos de uso principales

Los casos de uso encapsulan la lógica de negocio y permiten mantener la interfaz gráfica desacoplada de la persistencia.  Algunos de los más importantes son:

1. **Gestión de autenticación**: `AuthNotifier` gestiona el inicio de sesión, registro y renovación de tokens.  Utiliza `flutter_secure_storage` para persistir las credenciales y `RobleService.login()` para autenticar al usuario.
2. **Creación de cursos**: `CreateCourseUseCase` genera un código de inscripción único (6 caracteres alfanuméricos) y crea un nuevo `Course` asociado al docente.  La página de creación muestra directrices sobre la generación y el momento de compartir el código.
3. **Inscripción a cursos**: `EnrollToCourseUseCase` permite a un estudiante inscribirse a un curso mediante el `joinCode`.  Verifica que el curso exista, que esté activo y que el estudiante no sea el docente.  Si el estudiante ya estaba inscrito y suspendido, se reactiva la inscripción.
4. **Gestión de espacios de aprendizaje**: `CreateLearningSpaceUseCase`, `UpdateLearningSpaceUseCase`, `ReorderLearningSpacesUseCase` y `AutoRecalculateLearningSpaceWeightsUseCase` permiten crear, actualizar, reordenar y recalcular los pesos de los *LearningSpace*.  Cuando el modo de ponderación es automático, la suma de pesos se distribuye equitativamente.
5. **Gestión de lecciones y contenido**: se pueden crear lecciones dentro de un espacio, y luego añadir bloques de contenido (`ContentBlock`) de tipo texto, vídeo o PDF mediante casos de uso como `AddTextBlockUseCase` o `AddPdfBlockUseCase`.  Los bloques se pueden reordenar y editar.
6. **Grupos de trabajo**: Los docentes pueden crear grupos con un número máximo de integrantes (`maxMembers`) para tareas grupales.  Los estudiantes se unen o abandonan grupos mediante `JoinGroupUseCase` y `LeaveGroupUseCase`.
7. **Creación y evaluación de tareas**: `CreateTaskUseCase` admite tareas individuales o grupales, asignándoles un peso y fecha límite.  El docente define el porcentaje de evaluación docente (`teacherRatio`) y de pares (`peerRatio`); el modelo valida que la suma sea 100 %.  Para tareas con co‑evaluación se utiliza `ToggleTaskPeerReviewUseCase`.
8. **Gestión de entregas**: `TaskSubmission` representa el envío de una tarea.  Los estudiantes pueden guardar borradores, enviar la tarea (`status = submitted`) y, en el caso de grupos, evitar conflictos de edición mediante un semáforo (`isEditing` y `whoIsEditing`).  Los docentes califican con una nota y retroalimentación, y el sistema calcula la nota final en `TaskStudentGrade` combinando la calificación docente y la nota de pares.
9. **Co‑evaluación**: `TaskPeerReview` almacena las evaluaciones de pares.  El flujo está soportado por `CreateTaskPeerReviewUseCase`, `ListPeerReviewsForSubmissionUseCase` y `ValidatePeerReviewUseCase`.  `AiService.validatePeerReview()` envía la evaluación a un servicio externo de IA para verificar si es respetuosa y coherente antes de registrarla definitivamente.
10. **Cálculo y visualización de notas**: Use cases como `GetStudentGradesOverviewUseCase` y `GetTeacherGradesOverviewUseCase` agregan las notas de las tareas y generan estadísticas para la vista de dashboard de estudiantes y docentes.

## Navegación y presentación

La interfaz está dividida en una serie de páginas organizadas mediante navegación por rutas y un *bottom navigation bar* contextual:

- **AuthGate** decide si mostrar la pantalla de inicio de sesión/registro o la *HomePage* dependiendo del estado de autenticación.  La página de inicio permite alternar entre modo **iniciar sesión** y **registrarse** con animaciones, validación de correos y nombres de usuario y código de verificación.
- **HomePage** es el panel principal y se adapta según el rol del usuario:
  - Para **estudiantes**, muestra las tarjetas de cursos activos, inactivos y un botón para inscribirse mediante código.  También ofrece un **dashboard de notas** donde se muestran promedios, tareas con y sin co‑evaluación y un indicador de desempeño.
  - Para **docentes**, lista los cursos que han creado, con opciones para filtrarlos por estado y crear cursos nuevos.
- **CourseDetailPage** permite navegar a los *LearningSpace* asociados, ver su peso dentro del curso y acceder a acciones como crear espacio, editar o reordenar.  También muestra estadísticas de estudiantes inscritos.
- **LearningSpaceDetailPage** muestra las **lecciones** y **tareas** de ese espacio.  Desde aquí el docente crea nuevas lecciones, tareas o grupos, configura el modo de ponderación y reordena elementos.
- **LessonDetailPage** permite editar los **bloques de contenido** que componen la lección.  El editor de Markdown admite vista previa en vivo y se pueden incorporar vídeos o documentos PDF.
- **TaskDetailPage** se adapta al rol:
  - Para docentes, muestra la lista de entregas, permite calificarlas, ajustar ratios y activar/desactivar co‑evaluación.
  - Para estudiantes, permite acceder al editor de entrega (`TaskSubmissionEditorPage`), enviar la tarea, ver su estado y, si aplica, realizar la co‑evaluación de sus compañeros a través de un **wizard** guiado (`TaskPeerReviewWizardPage`).
- **GroupsPage** y **GroupDetailPage** gestionan los grupos de trabajo.  Los estudiantes pueden unirse a un grupo siempre que no exceda `maxMembers` y pueden abandonar el grupo.  El docente ve la composición y estado de cada grupo.
- **NotificationsPage** centraliza las notificaciones generadas por el sistema, como nuevas tareas, evaluaciones recibidas o cambios de estado.
- **SettingsPage** incluye opciones para cambiar el tema (claro/oscuro), gestionar sesión y ver información de la aplicación.

## Consideraciones de seguridad y buenas prácticas

- **Persistencia segura de credenciales**: Los tokens de acceso y refresco se almacenan con `flutter_secure_storage` y se actualizan automáticamente cuando es necesario.
- **Manejo de errores**: Cada operación asíncrona envuelve las excepciones en mensajes de error amigables para el usuario.  Los proveedores de estado propagan un flag `isLoading` y un campo `error` para que la interfaz muestre indicadores de carga o mensajes de fallo adecuados.
- **Internacionalización**: El proyecto soporta español e inglés.  La configuración de `Intl` establece la localización por defecto en español y se registra `FlutterQuillLocalizations` para el editor de texto.
- **Validación de co‑evaluaciones**: Para proteger a los estudiantes de comentarios irrespetuosos se integra `AiService.validatePeerReview()`, que analiza el contenido de la rúbrica y devuelve si es válida o no.  De este modo se mitigan abusos antes de almacenar la evaluación.

## Conclusiones

CourSEVEN propone una plataforma integral de aprendizaje donde la gestión de cursos, lecciones y tareas se complementa con un sistema de co‑evaluación.  Su arquitectura modular facilita la incorporación de nuevas funcionalidades, como otros tipos de rúbricas, informes o integraciones externas manteniendo un código limpio y bien organizado
