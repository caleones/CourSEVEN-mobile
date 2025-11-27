# CourSEVEN – Documentación técnica

## Introducción y propósito

CourSEVEN es un prototipo de aplicación móvil multiplataforma desarrollado en **Flutter** con arquitectura limpia.  El proyecto nace como propuesta de ingeniería para integrar un **modelo pedagógico basado en coevaluación entre pares** dentro de una ruta de aprendizaje estructurada.  La aplicación permite que un mismo usuario cree cursos (rol de docente) y se inscriba en cursos creados por otros (rol de estudiante), con lo que no existe un inicio de sesión separado: el rol se **infiere** según la relación con los recursos del curso (quien crea un curso actúa como docente, quien se enrola actúa como estudiante).  Los docentes pueden crear espacios de aprendizaje, lecciones y tareas; los estudiantes pueden entregar trabajos individuales o grupales y evaluar a sus compañeros mediante rúbricas.

El prototipo se integra con el servicio institucional **ROBLE** para autenticación y operaciones CRUD de datos.  En el diseño propuesto se definen tres orquestadores – transaccional, operacional y de inteligencia artificial – que median entre la aplicación y los servicios externos【763381898702026†L1138-L1204】.  Sin embargo, la versión implementada en este repositorio sólo incorpora el orquestador transaccional (autenticación/gestión de sesiones) y el orquestador operacional (operaciones CRUD); el orquestador de IA (para resúmenes automáticos de coevaluaciones) es conceptual y no está programado.

## Arquitectura del sistema

El repositorio sigue la **arquitectura limpia**, separando responsabilidades en capas bien definidas:

| Capa | Descripción |
| --- | --- |
| **Core** | Configuración global (rutas, temas, constantes) y servicios compartidos.  Destaca el `RobleService`, encargado de realizar las llamadas HTTP a la API de ROBLE, manejar tokens de acceso y refresco, y persistirlos de manera segura mediante `flutter_secure_storage`. |
| **Domain** | Contiene los **modelos de datos** (User, Course, LearningSpace, Lesson, Task, Enrollment, TaskSubmission, TaskPeerReview, TaskStudentGrade, etc.), los **repositorios** que abstraen las operaciones CRUD sobre la API, y los **casos de uso** que encapsulan la lógica de negocio.  Los casos de uso coordinan los repositorios para ejecutar operaciones de alto nivel (crear curso, listar aprendizajes, calcular calificaciones, etc.). |
| **Presentation** | Define la interfaz de usuario mediante páginas (`pages`), proveedores de estado (`providers`) y widgets reutilizables.  Utiliza Riverpod para gestión de estados y `Get` para navegación y rutas.  La página principal (`HomePage`) se divide en secciones de “Mi enseñanza” (cursos donde el usuario es docente) y “Mi aprendizaje” (cursos donde está inscrito), demostrando que el rol se infiere de los datos. |

### Orquestadores

El diseño teórico describe tres orquestadores【763381898702026†L1138-L1204】:

* **Orquestador transaccional**: gestiona autenticación y renovación de tokens con ROBLE mediante 2FA y correo electrónico.  Esta funcionalidad se implementa en `AuthNotifier` y `RobleService` en el código.  El usuario inicia sesión con su correo y contraseña, se almacenan de forma cifrada el `access_token` y `refresh_token`, y se proporciona un mecanismo para mantener la sesión.
* **Orquestador operacional**: integra y orquesta las operaciones CRUD de los diferentes recursos.  En el prototipo se materializa en los distintos **repositorios** (`CourseRepository`, `TaskRepository`, etc.) y en los **casos de uso** que los combinan para crear cursos, gestionar espacios de aprendizaje, tareas, grupos y evaluaciones.  Cada caso de uso realiza llamadas HTTP, manipula los modelos y devuelve objetos de dominio.
* **Orquestador de inteligencia artificial**: está pensado para construir prompts y generar resúmenes automáticos de coevaluaciones o dashboards analíticos【763381898702026†L1138-L1204】.  **No está implementado** en esta versión; toda la calificación se calcula determinísticamente (promediando la rúbrica de coevaluación).  La ausencia del orquestador de IA debe documentarse como trabajo futuro.

### Flujo de usuario y roles

1. **Autenticación única**: el usuario inicia sesión con sus credenciales de ROBLE.  No se almacena información explícita de rol en el modelo `User`; sólo se guarda id, email, nombre y fecha de creación.  La comprobación de rol se realiza evaluando si el usuario es creador de un curso (rol docente) o está inscrito en un curso (rol estudiante).  Por tanto, un mismo usuario puede ser simultáneamente docente en algunos cursos y estudiante en otros.
2. **Docente**: crea cursos mediante `CreateCourseUseCase`, genera códigos de inscripción únicos y define el peso de cada espacio de aprendizaje.  Dentro del curso crea **espacios de aprendizaje**, cada uno con un peso en el total del curso; en cada espacio puede añadir **lecciones** y **tareas**.  Las tareas pueden ser individuales o en grupo, tener fecha límite y asignar pesos para la calificación de docente y coevaluaciones.  El docente también puede calificar las entregas y agregar retroalimentación.
3. **Estudiante**: se inscribe en un curso introduciendo el código, accede a los espacios de aprendizaje, lee las lecciones (que pueden contener bloques de texto, vídeo o PDF) y presenta tareas.  En tareas grupales puede integrarse a un grupo mediante `joinGroupUseCase` y colaborar con sus compañeros.  Tras entregar una tarea grupal se activa el **wizard de coevaluación** (`TaskPeerReviewWizardPage`), donde cada estudiante evalúa a sus compañeros usando una rúbrica de tres criterios: participación, trabajo en equipo y responsabilidad, cada uno con un peso (0.4, 0.3 y 0.3 respectivamente).  El estudiante asigna un puntaje de 0 a 5 y escribe comentarios para fortalezas y aspectos a mejorar.
4. **Calificación**: el **use case** `CalculateFinalGradeUseCase` combina la calificación del docente y el promedio de coevaluaciones.  El peso de cada componente se define en la tarea (`teacherRatio` y `peerRatio`).  Los resultados se almacenan en `TaskStudentGrade` y se muestran en el **panel de calificaciones** del estudiante (`StudentGradesDashboardPage`), que resume el promedio general del curso y las contribuciones de docente y pares.

## Modelo de datos

El dominio está modelado con clases inmutables que reflejan las entidades del sistema.  La siguiente tabla resume las más relevantes:

| Entidad | Campos principales (resumen) | Propósito |
| --- | --- | --- |
| **User** | `id`, `email`, `firstName`, `lastName`, `username`, `createdAt`, `isActive` | Representa a cualquier usuario autenticado.  No almacena rol; se usa para identificar al creador de cursos o al estudiante en inscripciones. |
| **Course** | `id`, `name`, `description`, `teacherId`, `joinCode`, `createdAt`, `isActive`, `weightingMode`, `learningSpacesCount`, `studentsCount` | Curso creado por un docente.  Incluye un código de inscripción único generado al crear el curso y la modalidad de ponderación (automática o manual). |
| **LearningSpace** | `id`, `courseId`, `name`, `description`, `position`, `weight`, `weightingMode`, `createdAt`, `isActive`, `lessonsCount`, `tasksCount` | Espacio de aprendizaje dentro de un curso.  Tiene un peso que contribuye a la calificación total del curso y contiene lecciones y tareas. |
| **Lesson** | `id`, `learningSpaceId`, `title`, `description`, `position`, `createdAt`, `isActive`, `contentBlocksCount` | Lección que agrupa bloques de contenido (texto, vídeo o PDF). |
| **ContentBlock** | `id`, `lessonId`, `type` (`text`, `video`, `pdf`), `content`, `position`, `createdAt` | Bloque de contenido dentro de una lección; permite crear rutas de aprendizaje ricas. |
| **Task** | `id`, `learningSpaceId`, `title`, `description`, `position`, `type` (`individual` o `group`), `weight`, `dueDate`, `teacherRatio`, `peerRatio`, `createdBy`, `createdAt`, `isActive` | Tarea de evaluación.  Define si es individual o grupal, su peso en el espacio de aprendizaje y el porcentaje de nota asignado al docente y a la coevaluación. |
| **Enrollment** | `id`, `courseId`, `studentId`, `enrolledAt`, `canAccessCourse`, `isSuspended`, `finalGrade` | Relación que indica que un estudiante está inscrito en un curso.  Se usa para listar cursos del estudiante y determinar si puede acceder al contenido. |
| **LearningSpaceGroup** | `id`, `learningSpaceId`, `name`, `description`, `createdAt`, `membersCount` | Equipo para tareas grupales.  Cada estudiante se inscribe en un grupo para colaborar en una entrega. |
| **LearningSpaceGroupMembership** | `id`, `groupId`, `studentId`, `joinedAt`, `isActive` | Unión de un estudiante a un grupo. |
| **TaskSubmission** | `id`, `taskId`, `studentId` (para tareas individuales), `groupId` (para grupales), `status` (`draft`, `submitted`, `graded`), `submittedAt`, `isEditing`, `teacherGrade`, `teacherFeedback`, `createdAt`, `isActive` | Representa una entrega de tarea.  Puede estar en borrador, enviada o calificada.  Para tareas grupales se asocia a un grupo. |
| **TaskPeerReview** | `id`, `taskId`, `submissionId`, `reviewerId`, `targetStudentId`, `rubric`, `score`, `createdAt` | Resultado de la coevaluación.  Cada registro representa la evaluación de un estudiante hacia un compañero sobre una tarea grupal.  `rubric` contiene los tres criterios y sus puntuaciones; `score` es el promedio ponderado. |
| **TaskStudentGrade** | `id`, `taskId`, `studentId`, `submissionId`, `teacherComponent`, `peerComponent`, `finalGrade`, `calculatedAt` | Resultado final para cada estudiante en una tarea.  Se calcula combinando la nota del docente (`teacherComponent`) y la media de coevaluaciones (`peerComponent`). |

## Casos de uso implementados

El paquete `lib/domain/use_cases` contiene clases que implementan la lógica de negocio.  Algunos ejemplos:

* **Crear curso (`CreateCourseUseCase`)**: genera un código de inscripción único, inserta el curso a través del repositorio y lo devuelve con su identificador.
* **Actualizar curso y espacio de aprendizaje**: permite cambiar nombre, descripción, peso y modo de ponderación.  También recalcula pesos automáticamente cuando se insertan o reordenan espacios o tareas (`AutoRecalculateLearningSpaceWeightsUseCase`, `AutoRecalculateTaskWeightsUseCase`).
* **Inscribir estudiante (`EnrollToCourseUseCase`)**: añade una relación `Enrollment` entre el estudiante y un curso cuando ingresa el código de inscripción.
* **Gestionar grupos y membresías**: incluye crear grupos, unirse o abandonar un grupo, listar miembros (`CreateGroupUseCase`, `JoinGroupUseCase`, etc.).
* **Entregar tareas**: los estudiantes guardan borradores (`SaveSubmissionDraftUseCase`), envían la entrega (`SubmitTaskUseCase`) y el docente puede calificar (`GradeSubmissionUseCase`).
* **Coevaluación**: al finalizar una entrega grupal, cada estudiante evalúa a sus compañeros; las notas se almacenan mediante `CreateTaskPeerReviewUseCase` y pueden actualizarse con `UpdateTaskPeerReviewUseCase`.  El promedio de coevaluaciones se calcula con `CalculatePeerScoreUseCase`.
* **Calcular calificaciones**: `CalculateFinalGradeUseCase` combina la nota del docente y la coevaluación según los pesos definidos; `GetStudentGradesOverviewUseCase` construye el panel de calificaciones para el estudiante y muestra promedios globales, componentes y tareas destacadas.

## Tecnologías y dependencias

El proyecto está implementado en **Dart** utilizando **Flutter**.  Algunas librerías destacadas:

- **Flutter Riverpod**: gestión del estado reactivo.
- **GetX (Get)**: navegación y rutas.
- **Dio** y **http**: comunicación HTTP con la API de ROBLE.
- **shared_preferences**, **flutter_secure_storage** y **hive**: persistencia local de tokens y configuraciones.
- **intl** y **flutter_localizations**: soporte multilingüe (español e inglés).
- **flutter_markdown** y **flutter_quill**: edición y renderizado de contenido textual.

Además, se usa **dotenv** para cargar variables de entorno (`.env`) que contienen la URL base de la API y secretos.  El archivo `.env` debe incluir al menos `ROBLE_API_URL` y claves para autenticación.

## Construcción e instalación

1. **Requisitos previos**: tener instalado Flutter 3.10 o superior y un entorno de ejecución de Dart.  Para compilar para Android o iOS se necesita Android Studio o Xcode.
2. **Clonar el repositorio** y posicionarse en la raíz del proyecto.
3. **Configurar las variables de entorno**: crear un archivo `.env` copiando `.env.example` (si existe) e introducir la URL de la API de ROBLE y tokens de prueba.  Este archivo se incluye en `assets` para que `flutter_dotenv` pueda cargarlo.
4. Ejecutar `flutter pub get` para instalar dependencias.
5. Correr la aplicación con `flutter run` (para emuladores) o construir una APK con `flutter build apk`.  El proyecto es multiplataforma y soporta Android, iOS, web, Windows, macOS y Linux.

## Limitaciones y trabajo futuro

* **Sin orquestador de IA**: aunque el documento original describe un módulo de inteligencia artificial para generar resúmenes de coevaluaciones【763381898702026†L1138-L1204】, la versión actual no implementa ninguna integración de IA.  Todas las calificaciones se calculan mediante promedios simples y ponderaciones estáticas.  La incorporación de un orquestador de IA para elaborar dashboards más inteligentes o sugerencias automáticas constituye una línea futura de trabajo.
* **Rol implícito**: no existe un campo “rol” en el modelo de usuario; por lo tanto, la aplicación no impide que un estudiante cree cursos o que un docente se inscriba como estudiante.  Implementar un control de roles más estricto podría mejorar la experiencia y seguridad.
* **Documentación de usuario**: la aplicación carece de un manual de usuario detallado o tutorial integrado.  Sería conveniente añadir guías de navegación y vídeos para mejorar la usabilidad.
* **Licencia y comunidad**: el repositorio no incluye un archivo de licencia ni lineamientos de contribución; esto limita la adopción y colaboración externa.  Se recomienda añadir una licencia abierta (por ejemplo MIT o GPL) y un código de conducta.
* **Pruebas y validación**: actualmente no se incluyen pruebas automatizadas ni se cuenta con un experimento de validación del modelo pedagógico.  La fase de validación puede abordarse mediante evaluaciones heurísticas basadas en estándares de calidad de software (ISO 9126) y madurez de procesos (ISO 15504)【816343599882085†L169-L216】【437445147658686†L266-L303】, tal como se sugiere en el informe final.

## Conclusión

CourSEVEN es un prototipo funcional que integra un modelo de aprendizaje basado en proyectos y coevaluación entre pares.  A pesar de ser una versión temprana, demuestra cómo es posible utilizar **Flutter** y una arquitectura limpia para construir una aplicación educativa modular, extensible y multiplataforma.  La documentación aquí presentada describe su estructura interna y sus principales componentes para facilitar el entendimiento, mantenimiento y mejora futura del proyecto.