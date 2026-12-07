# User documentation

This document explains how to use the Inception stack as an end user or
administrator. For setup from scratch and internals, see `DEV_DOC.md`.

## 1. What the stack provides

| Service       | Role                                                        | How to reach it                     |
|---------------|-------------------------------------------------------------|-------------------------------------|
| **NGINX**     | Web server, the only entry point. HTTPS only (TLS 1.2/1.3). | `https://cehenrot.42.fr` (port 443) |
| **WordPress** | The website and its admin panel (runs with php-fpm).        | through NGINX                       |
| **MariaDB**   | The database that stores posts, pages, users, settings.     | internal only (not exposed)         |

Bonus services (only with `make bonus`):

| Service         | Role                                  | How to reach it                 |
|-----------------|---------------------------------------|---------------------------------|
| **Static site** | A simple HTML page (no PHP).          | `https://cehenrot.42.fr/siteweb/` or `http://cehenrot.42.fr:8080` |
| **Adminer**     | Web interface to browse the database. | `http://cehenrot.42.fr:8081`    |

## 2. Start and stop the project

All commands are run from the root of the repository, inside the VM.

| Command       | What it does                                                        |
|---------------|---------------------------------------------------------------------|
| `make`        | Builds the images (if needed) and starts the 3 mandatory services. |
| `make bonus`  | Same, plus the bonus services.                                      |
| `make down`   | Stops and removes the containers. **Data is kept.**                |
| `make clean`  | `down` + removes the images. **Data is kept.**                     |
| `make fclean` | Removes containers, images, volumes **and all data** in `~/data`.  |
| `make re`     | `fclean` then `make`: full reset, the site is reinstalled empty.   |

> `make fclean` deletes the website and the database for good. Use `make down`
> for a normal stop.

## 3. Access the website and the admin panel

1. The domain `cehenrot.42.fr` must point to the VM. In `/etc/hosts`:
   ```
   127.0.0.1   cehenrot.42.fr
   ```
2. Website: open **https://cehenrot.42.fr**
3. Admin panel: open **https://cehenrot.42.fr/wp-admin** and log in with the
   administrator account (see section 4).

The TLS certificate is self-signed: the browser shows a warning the first time.
Accept it to continue ("Advanced" → "Accept the risk"). Plain `http://` on
port 80 does not work, by design.

## 4. Credentials

Credentials are **never** stored in the git repository. They live in local
files, ignored by git:

| File                           | Content                                                  |
|--------------------------------|----------------------------------------------------------|
| `srcs/.env`                    | user names, emails, domain, database name (no passwords) |
| `secrets/wp_admin.txt`         | password of the WordPress administrator                  |
| `secrets/wp_user.txt`          | password of the second WordPress user                    |
| `secrets/db_password.txt`      | password of the database user (`MYSQL_USER`)             |
| `secrets/db_root_password.txt` | password of the MariaDB `root` user                      |

Each file in `secrets/` contains **only** the password. To read one:
`cat secrets/wp_admin.txt`.

WordPress accounts:

- **Administrator**: login = `WP_ADMIN_NAME` in `srcs/.env`, password in
  `secrets/wp_admin.txt`.
- **Second user** (role *author*): login = `WP_USER_NAME` in `srcs/.env`,
  password in `secrets/wp_user.txt`.

To change a password:

- **WordPress user**: change it from the admin panel (*Users → Profile*). The
  file in `secrets/` is only used for the first installation.
- **Any value in `secrets/` or `.env`**: it is only applied on the first
  installation. To apply new values, run `make fclean` then `make`. This
  deletes all data.

Keep these files private (`chmod 600 secrets/*`).

## 5. Check that everything runs correctly

```bash
docker ps
```
`nginx`, `wordpress` and `mariadb` must be `Up`, and `mariadb` must show
`(healthy)`.

```bash
curl -k -o /dev/null -w "%{http_code}\n" https://cehenrot.42.fr   # 200 = site OK
docker logs nginx          # logs of one service (also: wordpress, mariadb)
docker compose -f srcs/docker-compose.yml logs -f   # follow all logs
```

Check the database content:

```bash
docker exec -it mariadb mariadb -u wpuser -p     # password: secrets/db_password.txt
```
```sql
SHOW DATABASES;
USE wordpress;
SELECT user_login FROM wp_users;   -- the 2 WordPress users
```

If a container crashes, Docker restarts it automatically
(`restart: unless-stopped`). If something stays down, run `make down` then
`make`, and read the logs of the failing service.

> Note: in `docker logs mariadb`, a line `Access denied for user 'root'`
> every 30 seconds is normal. It comes from the health check, which only tests
> if the server answers.
