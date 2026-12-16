FROM python:3.13-slim AS build
COPY requirements.txt .
RUN pip install --no-cache-dir --target /packages -r requirements.txt

FROM python:3.13-slim
RUN apt-get update && apt-get upgrade -y && apt-get clean \
    && rm -rf /var/lib/apt/lists/* \
    && python -m pip uninstall -y pip
WORKDIR /app
COPY --from=build /packages /packages
COPY src/ ./src/
ENV PYTHONPATH=/packages AWS_DEFAULT_REGION=eu-west-2
USER 10001
EXPOSE 8080
CMD ["python", "-m", "uvicorn", "src.main:app", "--host", "0.0.0.0", "--port", "8080"]
