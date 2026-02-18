FROM node:22.22-slim AS build
RUN apt-get update \
 && apt-get install -y unzip curl ca-certificates openssl libsnappy-dev \
 && apt-get upgrade -y \
 && rm -rf /var/lib/apt/lists/*
WORKDIR /home/sunbird/telemetry
COPY ./telemetry-service.zip /home/sunbird/telemetry/
RUN unzip /home/sunbird/telemetry/telemetry-service.zip -d /home/sunbird/telemetry/

FROM node:22.22-slim
RUN useradd -rm -d /home/sunbird -s /bin/bash -g root -G sudo -u 1001 sunbird
RUN apt-get update \
 && apt-get install -y curl ca-certificates openssl libsnappy-dev \
 && apt-get upgrade -y \
 && rm -rf /var/lib/apt/lists/*
USER sunbird
RUN mkdir -p /home/sunbird/telemetry
WORKDIR /home/sunbird/telemetry/telemetry
COPY --from=build /home/sunbird/telemetry/telemetry/ /home/sunbird/telemetry/telemetry/
CMD ["node", "app.js"]