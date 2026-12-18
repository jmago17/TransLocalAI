# TransLocalAI · Auditoría diferencial del 17 de diciembre de 2026

Base local `4ff9353`, un repositorio con iOS, macOS, Share, Widgets y Core. Comparación con [octubre](https://chatgpt.com/space/page_e6d0cb26c02481918d8adbce06c67859), [noviembre](auditoria-2026-11-17.md) y la bitácora hasta el 14 de diciembre. Se omiten problemas ya descritos sin cambios. Las ubicaciones corresponden a esa revisión.

**Prioridad**. Proteger primero el audio pendiente. Después, evitar que los filtros eliminen contenido y que los resultados asíncronos reemplacen ediciones. No he identificado una crítica nueva. Alta indica posible pérdida de trabajo o cierre de la app. Media indica daño limitado a la salida o riesgo condicionado a un fallo previo. Baja indica impacto de rendimiento sin medir.

## TransLocal iOS

### I1 · Alta · Un fallo de lectura puede borrar la única grabación

`Transcriber/AudioRecorderManager.swift:358–379,401–405`, `Transcriber/RootTabView.swift:40–48`. Por inspección. Si el fichero existe pero AVAudioFile no consigue abrirlo, audioDuration devuelve cero. La recuperación interpreta ese cero como una grabación inferior a medio segundo, intenta borrar el CAF y retira la marca incluso si falla el borrado. Puede ocurrir al volver a primer plano. No requiere que falle CloudKit.

**Corrección**. Hacer que la lectura propague el error. Conservar archivo y marca ante lectura fallida o formato incierto, ofrecer reintento y limitar el descarte a una duración corta confirmada. En `TranscriberTests/RecordingRecoveryTests.swift:90–108` se prueba un audio legible de 0,1 s. Añadir un lector que falle una vez y luego devuelva una duración válida. Comprobar que se conserva el audio y aparece una sola entrada.

### I2 · Alta · Una marca de tiempo editable puede cerrar el detalle

`Core/TranscriptSegments.swift:385–393,448–449`, `Transcriber/SubtitleExport.swift:34–39`, `Transcriber/TranscriptionDetailView.swift:489`. Por inspección. En una primera línea `[9223372036854775807:00] Texto` cada componente cabe en Int de 64 bits, pero la multiplicación por 60 desborda. El menú analiza el texto para decidir si ofrece subtítulos. Basta evaluar la disponibilidad. Una cifra menor puede desbordar la conversión posterior a milisegundos si no hay límite de duración.

**Corrección**. Validar formato, signo y rangos, usar aritmética con detección de desbordamiento y acotar antes de convertir a milisegundos. Tratar marcas inválidas como texto. Probar ambos límites y la reapertura del detalle.

### I3 · Media · La exportación pierde líneas con la misma marca

`Core/TranscriptSegments.swift:351–379`. Reproducido en Swift con cues, sin tiempos precisos y duración de 5 s. La entrada `[00:01] Uno` seguida en otra línea de `[00:01] Dos` produce solo `Dos`. El inicio siguiente limita el fin de la primera línea al mismo instante de inicio y el guard la descarta. Afecta a SRT y WebVTT. El original permanece intacto.

**Corrección**. Agrupar inicios idénticos sin resolución suficiente y concatenar el texto en orden o repartir el intervalo hasta el siguiente inicio distinto. Mantener tiempos precisos diferentes cuando existan. Validar la conservación de ambas palabras en ambos formatos.

### I4 · Media · La recuperación puede duplicar entradas de SwiftData

`Transcriber/AudioRecorderManager.swift:366–396`. Por inspección. Un error de fetchCount equivale a cero. Si ya hay una fila y queda la marca, un fallo transitorio de consulta seguido de un guardado correcto crea otra fila para el mismo audio. Además, tras fallar save la inserción queda en el contexto compartido y una consulta posterior podría retirar la marca antes de persistir.

**Corrección**. Ante error de consulta conservar la marca y salir de esa iteración. Aislar la recuperación en un contexto propio, descartar su inserción fallida y confirmar la persistencia antes de retirar la marca. Inyectar fallos de lectura y escritura y verificar desde un contexto nuevo tras dos intentos.

## Core compartido por iOS, macOS y Share

### C1 · Alta · El filtro de eco elimina frases distintas

`Core/TranscriptSegments.swift:39–44,113–149,290–296`, `Core/WhisperDecodingSupport.swift:566`, `Core/VozTranscriptionEngine.swift:128`. Reproducido con tidy. Cuatro segmentos de cuatro segundos separados por un segundo, con «El responsable de compras es» seguido respectivamente de Ana, Luis, Lola y Juan, devuelven solo la frase de Ana. Basta compartir tres palabras consecutivas o las dos finales. Se pierden diferencias de significado antes del guardado. Afecta a Whisper y a Voz donde se incluye.

**Corrección**. Conservar por defecto las frases que difieran en nombres, cifras o negaciones. Exigir repetición completa normalizada y evidencia temporal para descartar automáticamente. Añadir una prueba de listas válidas junto a la de ecos reales.

### C2 · Alta · Whisper borra tramos aunque falle el reintento

`Core/WhisperDecodingSupport.swift:195–215,297–317,525–548`. Por inspección. En modo sin idioma fijo se toman solo los dos idiomas principales, aunque un tercero supere el 5 %. Si falla la extracción o todas las inferencias, best queda vacío. removeAll elimina igualmente el tramo original y merge recibe una lista vacía. También puede rechazar todos los candidatos por solapamiento o por estar en el margen. La métrica cuenta el tramo como reprocesado.

**Corrección**. Separar fallo técnico, cancelación y silencio confirmado. Calcular el reemplazo en una copia y aplicarlo solo si sobreviven candidatos dentro del intervalo. Conservar idiomas que superen el umbral independientemente del límite de candidatos. Probar tres idiomas al 50/30/20 %, error de extracción y candidatos fuera de rango.

## TransLocal macOS

### M1 · Alta · Un resultado tardío sobrescribe ediciones y mezcla reuniones

`TranscriberMac/MacMainView.swift:25–29,67–95,99–105,116–136`. Por inspección. Durante la tarea se deshabilitan los importadores, pero los editores siguen activos. Al terminar, la asignación de transcript o notes sustituye lo editado durante la espera. Además, al importar B después de A se conserva el título no vacío y las notas de A. Se pueden generar notas de B con el título de A. Es independiente del cierre de ventana descrito en noviembre.

**Corrección**. Asociar título, texto y notas a una revisión de documento. Al importar, ofrecer conservar el trabajo previo y abrir una revisión limpia. Si la revisión cambia durante la tarea, presentar el resultado por separado. Probar con una tarea suspendida, editar y después completarla.

### M2 · Baja · Lectura y análisis síncronos en la interfaz

`TranscriberMac/MacMainView.swift:87–106`. Por inspección. El callback del importador lee el archivo completo con Data(contentsOf:) y lo analiza antes de devolver el control. Un JSON grande o un archivo de acceso lento podría bloquear la ventana y elevar el pico de memoria. No se ha medido la pausa.

**Corrección**. Mover lectura y análisis a una función fuera del actor principal, mantener el acceso de seguridad hasta terminar y publicar solo el resultado vigente. Medir con un JSON grande y comprobar que la ventana responde durante la importación.

## Límites de verificación

Se ejecutó el archivo real Core/TranscriptSegments.swift mediante el intérprete Swift con entradas sintéticas en memoria. El resto es revisión estática. Sin Swift vacíos. No se ejecutaron builds, suite completa, grabaciones, inferencia, Instruments ni pruebas en dispositivo. No se verificaron firma, esquema de producción, sincronización entre dispositivos ni tráfico de red. La búsqueda en Swift de credenciales, Keychain y URLs y la revisión diferencial de permisos, dependencias y APIs no aportaron otro defecto nuevo demostrable. Sin hallazgo exclusivo nuevo en Widgets. No se ha medido cobertura porcentual ni consumo energético.

## Correcciones posteriores autorizadas el 17 de diciembre

- I1 e I4. La recuperación mantiene el CAF y la marca si falla la lectura, aísla los guardados, revierte inserciones fallidas y respeta las pendientes en la interfaz. Pruebas con un CAF ilegible seguido de un reintento válido y con una entrada aún sin guardar.
- I2 e I3. El reproductor y los subtítulos comparten la validación de marcas. Se agrupan inicios idénticos antes de recortar duraciones. Probados desbordamientos y conservación de ambas líneas en SRT y WebVTT.
- C1 y C2. Se elimina el filtro de coincidencia parcial, también en WhisperBench. Se conservan las frases distintas y se limita la deduplicación de líneas completas a repeticiones cercanas. Puede quedar más relleno. Whisper distingue idiomas presentes de candidatos a reintento y exige cobertura del punto medio de cada segmento sustituido. Probados tres idiomas, candidato ausente, fuera de rango y válido.
- M1 y M2. Durante las operaciones se bloquea la edición. Se confirma la sustitución del trabajo existente y cada importación aceptada renueva el título y vacía las notas. Lectura y análisis fuera del actor principal. Prueba aislada del analizador con 50.000 segmentos JSON.

Dos ejecuciones satisfactorias de 106 pruebas en 15 suites en iPhone 18 Pro simulado, sin MeetingNotesProbeTests ni UI tests. Compila macOS sin firma. Pendientes pruebas de interfaz, dispositivo físico, CloudKit y calidad de Whisper en reuniones reales. Sin commit ni push.
