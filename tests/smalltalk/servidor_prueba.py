from http.server import HTTPServer, BaseHTTPRequestHandler

class ServidorPrueba(BaseHTTPRequestHandler):
    def do_POST(self):
        cantidad = int(self.headers['Content-Length'])
        pregunta = self.rfile.read(cantidad).decode('utf-8')

        respuesta = 'Pregunta recibida: ' + pregunta
        respuesta += '\nRespuesta de prueba: pendiente de Prolog.'

        self.send_response(200)
        self.send_header('Content-Type', 'text/plain; charset=utf-8')
        self.end_headers()
        self.wfile.write(respuesta.encode('utf-8'))

HTTPServer(('127.0.0.1', 8081), ServidorPrueba).serve_forever()
