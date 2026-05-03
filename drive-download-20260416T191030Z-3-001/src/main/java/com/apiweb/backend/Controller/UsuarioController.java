package com.apiweb.backend.Controller;

import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.CrossOrigin;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import com.apiweb.backend.DTO.LoginRequest;
import com.apiweb.backend.Exception.BusinessException;
import com.apiweb.backend.Model.UsuarioModel;
import com.apiweb.backend.Service.IUsuarioService;

@RestController
@RequestMapping("/api/usuarios")
@CrossOrigin(originPatterns = {"http://localhost:*", "http://127.0.0.1:*"})
public class UsuarioController {

    private final IUsuarioService usuarioService;

    public UsuarioController(IUsuarioService usuarioService) {
        this.usuarioService = usuarioService;
    }

    @PostMapping("/registrar")
    public String registrar(@RequestBody UsuarioModel usuario) {
        return usuarioService.registrar(usuario);
    }

    @PostMapping("/login")
    public ResponseEntity<UsuarioModel> login(
            @RequestBody(required = false) LoginRequest request,
            @RequestParam(required = false) String correo,
            @RequestParam(required = false) String password) {
        String correoLogin = request != null && request.getCorreo() != null ? request.getCorreo() : correo;
        String passwordLogin = request != null && request.getPassword() != null ? request.getPassword() : password;

        if (correoLogin == null || correoLogin.isBlank() || passwordLogin == null || passwordLogin.isBlank()) {
            throw new BusinessException(HttpStatus.BAD_REQUEST, "Correo y password son obligatorios");
        }

        UsuarioModel usuario = usuarioService.login(correoLogin, passwordLogin);
        if (usuario == null) {
            throw new BusinessException(HttpStatus.UNAUTHORIZED, "Correo o contraseña incorrectos");
        }

        return ResponseEntity.ok(usuario);
    }
}
