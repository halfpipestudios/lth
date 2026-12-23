# Deploy en Oracle Cloud (gratis)

Una sola máquina corre todo: la web (Nuxt), PocketBase y Caddy, que se encarga del HTTPS.

- Web: `https://SITE_DOMAIN`
- Panel de PocketBase: `https://PB_DOMAIN/_/`

## 1. Crear la máquina

En [cloud.oracle.com](https://cloud.oracle.com). El registro pide celular y tarjeta. La región elegida al registrarse es la única donde hay recursos gratis.

**Compute → Instances → Create instance**

- Imagen: **Ubuntu 24.04**
- Shape: **VM.Standard.A1.Flex** (ARM), con **1 OCPU y 4 GB de RAM**. Alcanza de sobra.
- Que tenga **IP pública**, y guardá la clave SSH.
- Confirmá que diga **Always Free-eligible**.

Si dice "Out of capacity", no hay máquinas ARM libres: probá otro availability domain o más tarde.

## 2. Abrir los puertos

**Networking → Virtual Cloud Networks → tu VCN → Security Lists → Default → Add Ingress Rules**

| Source CIDR | Protocolo | Puerto destino |
|---|---|---|
| `0.0.0.0/0` | TCP | 80 |
| `0.0.0.0/0` | TCP | 443 |

No abras el 8090 ni el 3000. No uses `ufw`: Oracle avisa que puede dejar la máquina sin arrancar.

## 3. Apuntar los dominios

En el DNS, dos registros **A** a la IP pública de la máquina: uno para la web y otro para el panel.

Para probar sin tocar el sitio actual, usá primero un subdominio nuevo para la web (por ejemplo `nuevo.lemontreehostel.com.ar`). Cuando ande, cambiás el DNS del dominio principal y `SITE_DOMAIN`.

## 4. Instalar Docker

```bash
ssh ubuntu@IP_DE_LA_MAQUINA
```

Ya adentro, seguí la [guía oficial de Docker para Ubuntu](https://docs.docker.com/engine/install/ubuntu/#install-using-the-repository) (soporta ARM). Después:

```bash
sudo usermod -aG docker ubuntu
```

Salí y volvé a entrar para que tome efecto.

## 5. Configurar

```bash
git clone https://github.com/halfpipestudios/lth.git
```

```bash
cd lth/deploy/oracle && cp .env.example .env && nano .env
```

## 6. Cargar los datos (una sola vez)

Hacelo **antes** de levantar el sitio.

```bash
docker compose run --rm --no-deps -v "$PWD/../../pb_data:/seed:ro" pocketbase sh init-data.sh
```

Pide el email y la contraseña del nuevo admin. Copia el contenido y deja el servidor con su propio admin y sus propias claves. También activa un backup diario.

El `pb_data` del repo es de junio de 2025. Si producción tiene contenido más nuevo, bajá un backup de ahí, descomprimilo en la máquina y poné esa carpeta en lugar de `$PWD/../../pb_data`.

## 7. Levantar

```bash
docker compose up -d --build
```

El certificado HTTPS se pide solo y puede tardar un minuto. Los demás admins se crean desde el panel, en **Settings → Admins**.

## Actualizar la web

```bash
git pull && docker compose up -d --build
```

El contenido se edita en el panel y no hace falta volver a publicar.

## Backups

PocketBase guarda uno por día en `data/pb_data/backups` y conserva 7. **Están en la misma máquina**, y Oracle puede recuperar las máquinas gratuitas inactivas, así que hay que tener copias afuera:

- **Automático:** en el panel, **Settings → Backups**, configurar un almacenamiento S3 externo.
- **A mano**, desde tu computadora:

```bash
scp -r ubuntu@IP_DE_LA_MAQUINA:lth/deploy/oracle/data/pb_data/backups ./backups-lth
```

Un backup contiene las claves del panel: no lo subas al repo.

## Si algo falla

```bash
docker compose ps
```

```bash
docker compose logs --tail 50 caddy web pocketbase
```

- **No carga nada:** revisá los pasos 2 y 3. El DNS puede tardar en propagarse.
- **Error de certificado:** el dominio todavía no apunta a la máquina, o el puerto 80 está cerrado.
