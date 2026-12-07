# 1. Use Ubuntu as the base image
FROM ubuntu:24.04

# 2. Set working directory
WORKDIR /app

# 3. Install required dependencies
RUN apt-get update && apt-get install -y \
    bash \
    dos2unix \
    cowsay \
    fortune \
    netcat-openbsd \
    && rm -rf /var/lib/apt/lists/*
    
ENV PATH="/usr/games:/usr/bin:${PATH}"

# 4. Copy the Bash script into the container
COPY wisecow.sh .

# 5. Give execution permission
RUN chmod +x wisecow.sh
RUN dos2unix wisecow.sh

# 6. Expose application port
EXPOSE 4499

# 7. Start the application
CMD ["./wisecow.sh"]