FROM node:24.13.1-slim AS build
RUN apt-get update \
 && apt-get install -y unzip curl ca-certificates openssl libsnappy-dev \
 && apt-get upgrade -y \
 && rm -rf /var/lib/apt/lists/*
WORKDIR /home/sunbird/telemetry
COPY ./telemetry-service.zip /home/sunbird/telemetry/
RUN unzip /home/sunbird/telemetry/telemetry-service.zip -d /home/sunbird/telemetry/
WORKDIR /home/sunbird/telemetry/src
RUN npm prune --omit=dev

FROM node:24.13.1-slim
RUN cd /usr/local/lib/node_modules/npm && npm install tar@7.5.8 @isaacs/brace-expansion@5.0.1 && npm cache clean --force
RUN useradd -rm -d /home/sunbird -s /bin/bash -g root -G sudo -u 1001 sunbird
RUN apt-get update \
 && apt-get install -y curl ca-certificates openssl libsnappy-dev \
 && apt-get upgrade -y \
 && rm -rf /var/lib/apt/lists/*
USER sunbird
RUN mkdir -p /home/sunbird/telemetry
WORKDIR /home/sunbird/telemetry/src
COPY --from=build /home/sunbird/telemetry/src/ /home/sunbird/telemetry/src/
CMD ["node", "app.js"]