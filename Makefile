DOCKER_COMP = docker compose -f srcs/docker-compose.yml
DOCKER_COMP_BONUS = $(DOCKER_COMP) -f srcs/requirements/bonus/docker-compose-bonus.yml

DOWN = $(DOCKER_COMP_BONUS) down

all:
	mkdir -p ~/data/mariadb ~/data/wordpress
	$(DOCKER_COMP) up -d --build

bonus:
	$(DOCKER_COMP_BONUS) up -d --build

down:
	$(DOWN)

clean:
	$(DOWN) --rmi all

fclean:
	$(DOWN) --rmi all -v
	sudo rm -rf ~/data

re: fclean all

.PHONY: all down clean fclean re