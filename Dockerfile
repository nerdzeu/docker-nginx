FROM nginx:1.31.10-perl
LABEL maintainer="Paolo Galeone <nessuno@nerdz.eu>"

# the security updates Debian published after the base image was built
RUN apt-get update && apt-get upgrade -y && rm -rf /var/lib/apt/lists/*

# Create a group with a well-known id to work correctly with volumes
# and add the correct user to the group.
RUN groupadd -g 7777 nerdz && \
        gpasswd -a nginx nerdz
