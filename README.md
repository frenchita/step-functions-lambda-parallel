# AWS Step Functions con Lambda en paralelo

Despliega una máquina Standard que verifica inventario y envío en paralelo. El script comprueba una ejecución exitosa y dos fallidas, y cuenta los fallos registrados para distinguir cuándo se reintentó la tarea.

## Requisitos

Bash en Linux, macOS o WSL, Git, AWS CLI v2 y AWS SAM CLI. Usá una cuenta de pruebas con credenciales activas y permisos de CloudFormation y S3 para desplegar con SAM, permisos de IAM para crear y pasar los roles, y permisos sobre Lambda y Step Functions para crear y borrar los recursos y para iniciar y consultar las ejecuciones. El ejemplo usa el runtime administrado Node.js 24, así que hace falta una versión actual de AWS SAM CLI. Para compilar TypeScript necesitás Node.js 24 con npm. No necesitás Docker.

## Instalación

1. Cloná el repositorio y entrá a la carpeta:

```bash
git clone https://github.com/frenchita/step-functions-lambda-parallel.git
cd step-functions-lambda-parallel
```

2. Copiá la configuración de ejemplo:

```bash
cp .env.example .env
```

### Configuración

La única variable de `.env.example` es `AWS_REGION`. Ya viene con `us-east-1` como ejemplo; podés usar otra región de tu cuenta que tenga Lambda con Node.js 24 y Step Functions. La autenticación la resuelve AWS CLI desde tu perfil o sesión, no desde este archivo. Si usás SSO, iniciá sesión con el perfil que corresponda antes de continuar.

3. Cargá la configuración y verificá que estás en la cuenta correcta. Usá la misma terminal para el resto:

```bash
source .env
aws sts get-caller-identity --region "$AWS_REGION"
```

4. Instalá TypeScript y compilá. El resultado queda en `dist/app.mjs`, que es lo que empaqueta SAM:

```bash
npm install
npm run build
```

5. Desplegá el stack. SAM empaqueta el código y la definición y usa un bucket administrado. Esperá a que el despliegue termine. El nombre fijo del stack también se usa como nombre de la máquina de estados y en el script de pruebas.

```bash
sam deploy --template-file template.yaml --stack-name step-functions-lambda-demo --resolve-s3 --capabilities CAPABILITY_IAM --region "$AWS_REGION" --no-fail-on-empty-changeset
```

## Ejecutar y verificar

```bash
bash scripts/check.sh
```

Salida esperada. El formato del JSON puede variar:

```text
ok: SUCCEEDED
{"orderId":"demo-1","mode":"ok","checks":[{"check":"inventory","available":true},{"check":"shipping","method":"standard"}]}
invalid: FAILED (OrderProcessingFailed), fallos de inventario: 1
retry: FAILED (OrderProcessingFailed), fallos de inventario: 3
```

El caso inválido no se reintenta. El caso `retry` está diseñado para fallar en todas las invocaciones de inventario, así que deja un fallo inicial más dos de reintentos en el historial. El script sale con código distinto de cero si no coincide el estado, el contenido esperado, el error terminal o la cantidad de fallos esperada.

## Estructura

```text
.
├── .env.example       Región de ejemplo; no guarda credenciales.
├── .gitignore         Excluye la configuración local y los artefactos.
├── README.md          Instalación, pruebas y limpieza.
├── package.json       Script de compilación y TypeScript.
├── tsconfig.json      Opciones del compilador.
├── template.yaml      Recursos SAM, permisos y salida del ARN.
├── workflow.asl.json  Máquina de estados, ramas, reintentos y captura.
├── scripts/
│   └── check.sh       Ejecuta y verifica los tres escenarios.
└── src/
    └── app.mts        Handler de Lambda para inventario y envío.
```

## Limpieza

Step Functions, Lambda, S3 y CloudWatch pueden generar cargos. Borrá el stack al terminar:

```bash
sam delete --stack-name step-functions-lambda-demo --region "$AWS_REGION" --no-prompts
```

El bucket administrado de SAM puede seguir existiendo porque lo comparten otros despliegues. No borres el bucket entero por esta demo. Si Lambda creó un grupo de logs fuera del stack, revisalo en CloudWatch Logs y borralo si pertenece a esta función y no necesitás retenerlo.

## Solución de problemas

- `sam: command not found`: instalá AWS SAM CLI y verificá que la terminal la tenga en el `PATH`. Es distinta de AWS CLI.
- `Runtime` inválido para `nodejs24.x` al validar o desplegar: actualizá AWS SAM CLI, tu versión no conoce ese runtime.
- `Unable to locate credentials`: elegí el perfil correcto y, si usa IAM Identity Center, volvé a iniciar sesión. Repetí la comprobación de identidad.
- `Requires capabilities : [CAPABILITY_IAM]`: usá el comando de despliegue tal como aparece arriba. Ante `AccessDenied`, revisá los permisos de tu perfil: el flag no los otorga.
- `Stack with id step-functions-lambda-demo does not exist`: confirmá que el despliegue terminó y que el script corre en la misma cuenta y región.
- `La ejecución no terminó dentro del límite de la prueba`: abrí el ARN que imprime el script en la consola y revisá su historial. La salida del script no cancela la ejecución.

## Licencia

Dominio público ([The Unlicense](https://unlicense.org)). Podés usar, copiar, modificar, distribuir y vender este código, para lo que quieras, sin pedir permiso y sin nombrar al autor. Ver [LICENSE](LICENSE).

---

📖 Tutorial completo: https://danielsegovia.com/tutoriales/orquestar-lambdas-aws-step-functions/
