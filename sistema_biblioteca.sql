# SISTEMA DE BIBLIOTECA
# Permite gerir livros, autores, clientes e empréstimos na biblioteca
# Estrutura do banco de dados:
# - Tabela livros: armazena informações sobre os livros disponíveis
# - Tabela autores: armazena informações sobre os autores dos livros
# - Tabela clientes: armazena informações sobre os clientes da biblioteca
# - Tabela emprestimos: armazena informações sobre os empréstimos de livros pelos clientes
# Autor: Ruben Fernandes
# Data: 2026-09-23

CREATE DATABASE IF NOT EXISTS biblioteca_sistema;
USE biblioteca_sistema;

-- 1. Tabela categorias
CREATE TABLE IF NOT EXISTS categorias (
    id_categoria INT AUTO_INCREMENT PRIMARY KEY,
    nome VARCHAR(100) NOT NULL
);

-- 2. Tabela autores
CREATE TABLE IF NOT EXISTS autores (
    id INT AUTO_INCREMENT PRIMARY KEY,
    nome VARCHAR(100) NOT NULL,
    nascimento DATE,
    nacionalidade VARCHAR(50)
);

-- 3. Tabela livros
CREATE TABLE IF NOT EXISTS livros (
    id INT AUTO_INCREMENT PRIMARY KEY,
    titulo VARCHAR(100) NOT NULL,
    autor_id INT NOT NULL,
    categoria_id INT NOT NULL,
    ano INT CHECK (ano > 1800),
    disponivel BOOLEAN NOT NULL DEFAULT TRUE,
    FOREIGN KEY (autor_id) REFERENCES autores(id) ON DELETE CASCADE ON UPDATE CASCADE,
    FOREIGN KEY (categoria_id) REFERENCES categorias(id_categoria) ON DELETE CASCADE ON UPDATE CASCADE
);

-- 4. Tabela users
CREATE TABLE IF NOT EXISTS users (
    users_id INT AUTO_INCREMENT PRIMARY KEY,
    nome VARCHAR(100) NOT NULL,
    email VARCHAR(100) NOT NULL UNIQUE,
    telefone VARCHAR(20),
    endereco VARCHAR(200)
);

-- 5. Tabela emprestimos
CREATE TABLE IF NOT EXISTS emprestimos (
    id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    livro_id INT NOT NULL,
    data_emprestimo DATE NOT NULL,
    data_devolucao DATE,
    FOREIGN KEY (user_id) REFERENCES users(users_id) ON DELETE CASCADE ON UPDATE CASCADE,
    FOREIGN KEY (livro_id) REFERENCES livros(id) ON DELETE CASCADE ON UPDATE CASCADE
);

-- 6. Tabela reservas
CREATE TABLE IF NOT EXISTS reservas (
    id_reserva INT AUTO_INCREMENT PRIMARY KEY,
    livro_id INT NOT NULL,
    user_id INT NOT NULL,
    data_reserva DATE NOT NULL,
    FOREIGN KEY (livro_id) REFERENCES livros(id) ON DELETE CASCADE ON UPDATE CASCADE,
    FOREIGN KEY (user_id) REFERENCES users(users_id) ON DELETE CASCADE ON UPDATE CASCADE
);

 -- 7. Trigger para verificar disponibilidade de livros antes do empréstimo
DELIMITER $$
CREATE TRIGGER trg_verificar_disponibilidade
BEFORE INSERT ON emprestimos
FOR EACH ROW
BEGIN
    DECLARE livro_disponivel BOOLEAN;
    SELECT disponivel INTO livro_disponivel
    FROM livros WHERE id = NEW.livro_id;

    IF livro_disponivel = FALSE THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Livro indisponível para empréstimo';
    END IF;
END$$
DELIMITER ;

-- 8. Trigger para marcar livro como disponível após devolução
DELIMITER $$
CREATE TRIGGER trg_marcar_disponivel
AFTER UPDATE ON emprestimos
FOR EACH ROW
BEGIN
    IF OLD.data_devolucao IS NULL AND NEW.data_devolucao IS NOT NULL THEN
        UPDATE livros
        SET disponivel = TRUE
        WHERE id = NEW.livro_id;
    END IF;
END$$
DELIMITER ;

-- 9. Trigger para evitar reservas duplicadas
DELIMITER $$
CREATE TRIGGER trg_reserva_duplicada
BEFORE INSERT ON reservas
FOR EACH ROW
BEGIN
    IF EXISTS (
        SELECT 1 FROM reservas
        WHERE livro_id = NEW.livro_id
          AND user_id = NEW.user_id
    )
    THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Reserva duplicada para o mesmo livro e usuário';
    END IF;
END$$
DELIMITER ;

-- 10. Procedure para emprestar livro
DELIMITER $$
CREATE PROCEDURE emprestar_livro(IN p_user_id INT, IN p_livro_id INT)
BEGIN 
    DECLARE livro_disponivel BOOLEAN;

    SELECT disponivel INTO livro_disponivel
    FROM livros
    WHERE id = p_livro_id;

    IF livro_disponivel = FALSE THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Livro indisponível para empréstimo';
    ELSE
        INSERT INTO emprestimos (user_id, livro_id, data_emprestimo)
        VALUES (p_user_id, p_livro_id, CURDATE());

        UPDATE livros
        SET disponivel = FALSE
        WHERE id = p_livro_id;
    END IF;
END$$
DELIMITER ;

-- 11. Procedure para devolver livro
DELIMITER $$
CREATE PROCEDURE devolver_livro(IN p_emprestimo_id INT)
BEGIN
    DECLARE v_livro_id INT;

    SELECT livro_id INTO v_livro_id
    FROM emprestimos
    WHERE id = p_emprestimo_id;

    UPDATE emprestimos
    SET data_devolucao = CURDATE()
    WHERE id = p_emprestimo_id;

    UPDATE livros
    SET disponivel = TRUE
    WHERE id = v_livro_id;
END$$
DELIMITER ;

-- 12. Procedure para reservar livro
DELIMITER $$
CREATE PROCEDURE reservar_livro(IN p_user_id INT, IN p_livro_id INT)
BEGIN
    IF EXISTS (
        SELECT 1 FROM reservas
        WHERE livro_id = p_livro_id
          AND user_id = p_user_id
    )
    THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Reserva duplicada para o mesmo livro e usuário';
    ELSE
        INSERT INTO reservas (livro_id, user_id, data_reserva)
        VALUES (p_livro_id, p_user_id, CURDATE());
    END IF;
END$$

-- 13. Procedure para listar livros disponíveis
DELIMITER $$
CREATE PROCEDURE listar_livros_disponiveis()
BEGIN
    SELECT l.id,
           l.titulo,
           a.nome AS autor,
           l.ano
    FROM livros l
    JOIN autores a ON l.autor_id = a.id
    WHERE l.disponivel = TRUE;
END$$
DELIMITER ;

-- Indexes for optimizing queries
CREATE INDEX idx_livros_autor ON livros(autor_id);
CREATE INDEX idx_livros_categoria ON livros(categoria_id);

CREATE INDEX idx_emprestimos_user ON emprestimos(user_id);
CREATE INDEX idx_emprestimos_livro ON emprestimos(livro_id);

CREATE INDEX idx_reservas_user ON reservas(user_id);
CREATE INDEX idx_reservas_livro ON reservas(livro_id);

CREATE INDEX idx_livros_disponivel ON livros(disponivel);

CREATE UNIQUE INDEX idx_reserva_unica ON reservas(livro_id, user_id);

CREATE INDEX idx_livros_titulo ON livros(titulo);
CREATE INDEX idx_livros_ano ON livros(ano);

-- 14. View para listar livros completos com autor e categoria
CREATE VIEW vw_livros_completos AS
SELECT 
    l.id,
    l.titulo,
    a.nome AS autor,
    c.nome AS categoria,
    l.ano,
    l.disponivel
FROM livros l
JOIN autores a ON l.autor_id = a.id
JOIN categorias c ON l.categoria_id = c.id_categoria;

-- 15. View para listar livros disponíveis com autor e categoria
CREATE VIEW vw_livros_disponiveis AS
SELECT 
    l.id,
    l.titulo,
    a.nome AS autor,
    c.nome AS categoria,
    l.ano
FROM livros l
JOIN autores a ON l.autor_id = a.id
JOIN categorias c ON l.categoria_id = c.id_categoria
WHERE l.disponivel = TRUE;

-- 16. View para listar reservas ativas
CREATE VIEW vw_emprestimos_ativos AS
SELECT 
    e.id AS emprestimo_id,
    u.nome AS user,
    l.titulo AS livro,
    e.data_emprestimo
FROM emprestimos e
JOIN users u ON e.user_id = u.users_id
JOIN livros l ON e.livro_id = l.id
WHERE e.data_devolucao IS NULL;

-- 17. View para listar histórico de empréstimos
CREATE VIEW vw_historico_emprestimos AS
SELECT 
    e.id AS emprestimo_id,
    u.nome AS user,
    l.titulo AS livro,
    e.data_emprestimo,
    e.data_devolucao
FROM emprestimos e
JOIN users u ON e.user_id = u.users_id
JOIN livros l ON e.livro_id = l.id
WHERE e.data_devolucao IS NOT NULL;


INSERT INTO categorias (nome) VALUES
('Romance'), ('Ficção'), ('Terror'), ('História'), ('Tecnologia'), ('Comédia');

INSERT INTO autores (nome, nascimento, nacionalidade) VALUES
('José Saramago', '1922-11-16', 'Português'),
('Stephen King', '1947-09-21', 'Americano'),
('George Orwell', '1903-06-25', 'Britânico'),
('J.K. Rowling', '1965-07-31', 'Britânica'),
('Agatha Christie', '1890-09-15', 'Britânica');

INSERT INTO users (nome, email, telefone, endereco) VALUES
('Ruben', 'ruben@example.com', '123456789', 'Rua A, 123'),
('Maria', 'maria@example.com', '987654321', 'Rua B, 456'),
('João', 'joao@example.com', '456123789', 'Rua C, 789');

INSERT INTO livros (titulo, autor_id, categoria_id, ano) VALUES
('Ensaio sobre a Cegueira', 1, 1, 1995),
('O Iluminado', 2, 3, 1977),
('1984', 3, 2, 1949),
('Harry Potter e a Pedra Filosofal', 4, 2, 1997),
('Assassinato no Expresso do Oriente', 5, 1, 1934);

CALL emprestar_livro(1,1);
CALL devolver_livro(1);
CALL reservar_livro(2, 3);

SELECT * FROM vw_livros_disponiveis;
SELECT * FROM vw_emprestimos_ativos;
SELECT * FROM vw_historico_emprestimos;













