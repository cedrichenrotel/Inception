# Developer documentation

How to set up, build, run and maintain the Inception stack. For daily use, see
`USER_DOC.md`.

## 1. Set up the environment from scratch

### Prerequisites

- A Linux virtual machine (the project must run in a VM).
- Docker Engine and the Docker Compose plugin (`docker compose version`).
- `make`, `git`, and `sudo` rights. Your user should be in the `docker` group.
- The domain in `/etc/hosts`:
  ```
  127.0.0.1   cehenrot.42.fr
  ```

### Clone

```bash
git clone <repository-url> inception && cd inception
```

### Create the configuration files (not in git)

`secrets/` and `srcs/.env` are listed in `.gitignore`. They must be created by
hand after each fresh clone, otherwise `docker compose` fails because the
secret files do not exist.

**`srcs/.env`**: non-secret settings, loaded with `env_file:`.

```dotenv
DOMAIN_NAME=cehenrot.42.fr

# MARIADB
MYSQL_DATABASE=wordpress
MYSQL_USER=wpuser

# WORDPRESS
WP_TITLE=Inception

# WORDPRESS ADMIN (the name must not contain "admin" / "administrator")
WP_ADMIN_NAME=<admin_login>
WP_ADMIN_EMAIL=<admin_email>

# WORDPRESS USER
WP_USER_NAME=<user_login>
WP_USER_EMAIL=<user_email>
```

**`secrets/`**: passwords, given to containers as Docker secrets.

```bash
mkdir -p secrets
printf '%s' '<db_user_password>'  > secrets/db_password.txt
printf '%s' '<db_root_password>'  > secrets/db_root_password.txt
cat > secrets/credentials.txt <<'EOF'
WP_ADMIN_PASSWORD=<admin_password>
WP_USER_PASSWORD=<user_password>
EOF
chmod 600 secrets/*
```

- `db_password.txt` and `db_root_password.txt` contain **only** the password.
  They are read with `cat`.
- `credentials.txt` is **sourced** by `setup.sh` (`. /run/secrets/credentials`),
  so it must use the shell format `KEY=value`, with no spaces around `=`.

## 2. Build and launch

```bash
make          # mandatory part
make bonus    # mandatory part + siteweb + adminer
```

`make` does:

1. `mkdir -p ~/data/mariadb ~/data/wordpress`. These folders must exist before
   `up`: the volumes are mounted on them.
2. `docker compose -f srcs/docker-compose.yml up -d --build`:
   - builds the images from `srcs/requirements/*/Dockerfile`, each one named
     after its service (`nginx:1.0`, `wordpress:1.0`, `mariadb:1.0`). With
     `pull_policy: build`, nothing is pulled from Docker Hub except
     `debian:bookworm`;
   - creates the network `srcs_inception`, the volumes and the secrets;
   - starts `mariadb`, then `wordpress`, then `nginx` (`depends_on`).

First start, done by the scripts:

- `mariadb/tools/init.sh`: if `/var/lib/mysql/$MYSQL_DATABASE` does not exist,
  it starts a temporary server, creates the database and the user, sets the
  root password, then stops it. Finally `exec mariadbd`, so MariaDB becomes
  PID 1.
- `wordpress/tools/setup.sh`: if `wp-config.php` does not exist, it downloads
  WordPress with wp-cli and waits for MariaDB (loop on `wp config create`). It
  then installs the site, creates the admin and the second user. Finally
  `exec php-fpm8.2 -F`, so php-fpm runs in the foreground as PID 1.

On the next starts, the data is already in the volumes, so the init part is
skipped.

`make bonus` uses two compose files (`-f srcs/docker-compose.yml -f
srcs/requirements/bonus/docker-compose-bonus.yml`). Compose merges them into
one project, so the bonus services reuse the `inception` network defined in
the first file.

## 3. Manage containers and volumes

### Makefile targets

| Target        | Command run                                              |
|---------------|----------------------------------------------------------|
| `make down`   | `docker compose ... down`                                |
| `make clean`  | `down --rmi all` (also removes the images)               |
| `make fclean` | `down --rmi all -v`, `sudo rm -rf ~/data`, `docker system prune -af` |
| `make re`     | `fclean` + `all`                                         |

> `docker system prune -af` removes **all** unused images and build cache on
> the machine, not only the ones of this project.

### Useful Docker commands

```bash
docker ps -a                                   # containers and status
docker compose -f srcs/docker-compose.yml ps   # same, for this project only
docker compose -f srcs/docker-compose.yml logs -f wordpress   # follow logs
docker exec -it wordpress bash                 # shell in a container
docker top mariadb                             # processes of a container (PID 1)
docker compose -f srcs/docker-compose.yml build --no-cache nginx   # rebuild one image
docker compose -f srcs/docker-compose.yml up -d --build nginx      # recreate one service
docker restart nginx                           # restart one container

docker network ls                              # srcs_inception (bridge)
docker network inspect srcs_inception          # containers on the network + IPs

docker volume ls                               # srcs_volume_mariadb, srcs_volume_wordpress
docker volume inspect srcs_volume_mariadb      # shows device: /home/cehenrot/data/mariadb
```

WordPress from the command line:

```bash
docker exec wordpress wp user list --allow-root --path=/var/www/html
docker exec wordpress wp post list --allow-root --path=/var/www/html
```

## 4. Where data is stored and how it persists

| Data                                                    | In the container                 | Named volume             | On the host                     |
|---------------------------------------------------------|----------------------------------|--------------------------|---------------------------------|
| Database (posts, users, settings)                       | `/var/lib/mysql` (mariadb)       | `srcs_volume_mariadb`    | `/home/cehenrot/data/mariadb`   |
| WordPress files (PHP, themes, plugins, uploads, `wp-config.php`) | `/var/www/html` (wordpress + nginx) | `srcs_volume_wordpress` | `/home/cehenrot/data/wordpress` |

- These are **named volumes**, managed by Docker. They use the `local` driver
  with `driver_opts` (`type: none`, `o: bind`, `device: ${HOME}/data/...`).
  This places their data in `/home/cehenrot/data`, as required by the subject.
  They are not bind mounts declared in the services.
- NGINX mounts the WordPress volume too, so it can serve static files (CSS,
  images) directly and pass `.php` requests to `wordpress:9000` (FastCGI).
- Persistence:
  - `make down`, `make clean`, a crash or a reboot → **data kept**: the
    containers are recreated and the scripts see the existing data.
  - `make fclean` → **data deleted** (`-v` removes the volumes and
    `rm -rf ~/data` removes the files).
- Files in `~/data/mariadb` belong to the `mysql` user of the container
  (shown as another user on the host), so `sudo` is needed to delete them.

## 5. Project layout

```
.
├── Makefile
├── README.md / USER_DOC.md / DEV_DOC.md
├── secrets/                     # not in git
└── srcs/
    ├── .env                     # not in git
    ├── docker-compose.yml       # nginx, wordpress, mariadb, network, volumes, secrets
    └── requirements/
        ├── nginx/               # Dockerfile, conf/default.conf (TLS, FastCGI)
        ├── wordpress/           # Dockerfile, conf/www.conf (listen 9000), tools/setup.sh
        ├── mariadb/             # Dockerfile, conf/50-server.cnf, tools/init.sh
        └── bonus/               # docker-compose-bonus.yml, siteweb/, adminer/
```
