FROM python:3.12-slim
WORKDIR /app
RUN pip install --no-cache-dir redis==5.2.1
COPY app.py RESPONSE_DELAY ./
RUN python -c "from app import DELAY; print(DELAY)"
USER 10001:10001
EXPOSE 8000
CMD ["python", "-u", "app.py"]
