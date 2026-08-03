FROM registry.gitlab.com/fdroid/fdroidserver:buildserver AS base
ENV ANDROID_SDK_ROOT=/opt/android-sdk
ENV ANDROID_NDK_VERSION=28.0.13004108
ENV ANDROID_HOME=$ANDROID_SDK_ROOT
ENV PATH=$PATH:$ANDROID_SDK_ROOT/cmdline-tools/latest/bin:$ANDROID_SDK_ROOT/platform-tools

USER root

RUN apt-get update && \
    apt-get install -y \
        make \
        g++ \
        libc-dev \
        cmake \
        ninja-build \
        libclang-dev \
        rustup \
        wget \
        ca-certificates \
        gnupg && \
    wget -qO - https://packages.adoptium.net/artifactory/api/gpg/key/public | gpg --dearmor -o /usr/share/keyrings/adoptium.gpg && \
    echo "deb [signed-by=/usr/share/keyrings/adoptium.gpg] https://packages.adoptium.net/artifactory/deb trixie main" \
        > /etc/apt/sources.list.d/adoptium.list && \
    apt-get update && \
    apt-get install -y temurin-17-jdk && \
    update-alternatives --set java /usr/lib/jvm/temurin-17-jdk-amd64/bin/java && \
    update-alternatives --set javac /usr/lib/jvm/temurin-17-jdk-amd64/bin/javac && \   
    rm -rf /var/lib/apt/lists/*

RUN sdkmanager "ndk;${ANDROID_NDK_VERSION}" "platforms;android-34" "build-tools;34.0.0"

ENV ANDROID_NDK_ROOT=$ANDROID_SDK_ROOT/ndk/$ANDROID_NDK_VERSION
ENV ANDROID_NDK_HOME=$ANDROID_SDK_ROOT/ndk/$ANDROID_NDK_VERSION

FROM base AS main
ARG CUSTOM_ARCH="aarch64-linux-android x86_64-linux-android"
ENV RUSTUP_HOME=/home/vagrant/.rustup
ENV CARGO_HOME=/home/vagrant/.cargo
ENV PATH="$CARGO_HOME/bin:$PATH"
RUN mkdir -p /home/vagrant && \
    rustup default 1.88.0 && \
    rustup target add ${CUSTOM_ARCH} armv7-linux-androideabi && \
    cargo install cargo-ndk@4.1.2 --locked && \
    chmod -R a+rwX /home/vagrant

RUN git config --system core.abbrev 10

WORKDIR /build/build/dev.davidv.translator

RUN echo "sdk.dir=${ANDROID_SDK_ROOT}" > local.properties
RUN mkdir /.gradle && chmod a+rw /.gradle
RUN mkdir /.android && chmod a+rw /.android
RUN chmod -R a+rwX /build

CMD ["./gradlew", "assembleRelease"]
