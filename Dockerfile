FROM ubuntu:22.04

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y \
    build-essential cmake \
    qtbase5-dev qtbase5-private-dev qtscript5-dev libqt5svg5-dev qttools5-dev \
    libqt5opengl5-dev qtmultimedia5-dev libqt5serialport5-dev \
    qtpositioning5-dev libqt5charts5-dev zlib1g-dev libgl1-mesa-dev \
    && rm -rf /var/lib/apt/lists/*

COPY stellarium /build/stellarium

WORKDIR /build/stellarium/build
RUN cmake -DCMAKE_BUILD_TYPE=Release \
    -DENABLE_TESTING=OFF \
    -DENABLE_QTWEBENGINE=OFF \
    .. && \
    make -j$(nproc) && \
    make install

ENV DISPLAY=:0
WORKDIR /root
CMD ["/usr/local/bin/stellarium", "--startup-script", "/dev/null", "--full-screen", "no"]
