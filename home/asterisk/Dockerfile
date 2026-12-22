FROM alpine:3.24
RUN apk add --no-cache asterisk asterisk-srtp ca-certificates tzdata
COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod 0755 /usr/local/bin/entrypoint.sh
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
