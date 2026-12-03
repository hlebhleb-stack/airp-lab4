package com.example.service;

import javax.ws.rs.GET;
import javax.ws.rs.Path;
import javax.ws.rs.QueryParam;
import javax.ws.rs.DefaultValue;
import javax.ws.rs.Produces;
import javax.ws.rs.core.MediaType;
import javax.ws.rs.core.Response;

@Path("/")
public class VariantResource {
    @GET @Path("calculate") @Produces("text/plain; charset=UTF-8")
    public Response calculate(@QueryParam("expression") @DefaultValue("") String expression) {
        try {
            return Response.ok(LabFunctions.calculate(expression)).build();
        } catch (IllegalArgumentException | ArithmeticException e) {
            return Response.status(400).entity("Ошибка: " + e.getMessage()).build();
        }
    }

    @GET @Path("translate") @Produces("text/plain; charset=UTF-8")
    public String translate(@QueryParam("word") @DefaultValue("") String word) {
        return LabFunctions.translate(word);
    }

    @GET @Path("html") @Produces(MediaType.TEXT_HTML + "; charset=UTF-8")
    public Response html() {
        return Response.ok(LabFunctions.html())
            .header("Content-Disposition", "inline; filename=variant3.html").build();
    }
}
