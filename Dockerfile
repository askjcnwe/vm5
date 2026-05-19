FROM ubuntu:22.04

ENV DEBIAN_FRONTEND=noninteractive
ENV TZ=UTC

RUN apt-get update && apt-get install -y \
    haxe \
    neko \
    nodejs \
    npm \
    g++ \
    make \
    cmake \
    libgc-dev \
    curl \
    && rm -rf /var/lib/apt/lists/*

RUN haxelib setup /usr/share/haxelib

RUN haxelib install hxcpp

WORKDIR /app

COPY src/           /app/src/
COPY build-cpp.hxml /app/build-cpp.hxml
COPY build-js.hxml  /app/build-js.hxml
COPY build-node.hxml /app/build-node.hxml
COPY web/           /app/web/
COPY test_data/     /app/test_data/

# JS браузерная версия (MainWeb — использует window/Canvas, только для браузера)
RUN haxe build-js.hxml && echo "JS browser build OK"

# JS Node.js версия (MainNode — консольный вывод через process.stdout)
RUN haxe build-node.hxml && echo "JS node build OK"

# C++ версия
RUN haxe build-cpp.hxml && echo "C++ build OK"

CMD ["./bin/cpp/Main"]