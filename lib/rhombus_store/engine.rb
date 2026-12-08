module RhombusStore
  class Engine < ::Rails::Engine

    # Admin backend JavaScript (see RhombusCore::AdminAssets), when rhombus_core has it.
    initializer "rhombus_store.admin_assets" do
      if defined?(RhombusCore::AdminAssets)
        RhombusCore::AdminAssets.add_source(root.join("public/rhombus_store/admin"))
        %w[item_lookup totals batch_status product_labels].each do |name|
          RhombusCore::AdminAssets.register_controller("store--#{name.tr('_', '-')}", "js/controllers/store/#{name}_controller.js")
        end
      end
    end
    
    initializer :append_migrations do |app|
      unless app.root.to_s.match root.to_s
        app.config.paths["db/migrate"].concat config.paths["db/migrate"].expanded
      end
    end
    
  end
end
