FROM debian:bookworm

RUN apt-get update 
RUN apt-get install --no-install-recommends -y mariadb-server 
RUN rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/* 
RUN mkdir -p /run/mysqld 
RUN chown mysql:mysql /run/mysqld

COPY conf/50-server.cnf \
    /etc/mysql/mariadb.conf.d/50-server.cnf
COPY tools/init.sh /usr/local/bin/

EXPOSE 3306

HEALTHCHECK --start-period=5m \
  CMD mariadb-admin ping --silent || exit 1


RUN chmod +x /usr/local/bin/init.sh

CMD ["init.sh"]