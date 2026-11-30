class RemoveUniqueIndexFromEdimVisits < ActiveRecord::Migration[7.0]
  def change
    # Remove the foreign key constraint first (if it exists)
    if foreign_key_exists?(:edim_visits, :edim_patients)
      remove_foreign_key :edim_visits, :edim_patients
    end
    
    # Remove the unique constraint (if it exists)
    if index_exists?(:edim_visits, [:edim_patient_id, :visit_date], unique: true)
      remove_index :edim_visits, [:edim_patient_id, :visit_date]
    end
    
    # Add a non-unique index for performance (if it doesn't exist)
    unless index_exists?(:edim_visits, [:edim_patient_id, :visit_date])
      add_index :edim_visits, [:edim_patient_id, :visit_date]
    end
    
    # Re-add the foreign key constraint (if the table and column exist)
    if table_exists?(:edim_patients) && column_exists?(:edim_visits, :edim_patient_id) && !foreign_key_exists?(:edim_visits, :edim_patients)
      add_foreign_key :edim_visits, :edim_patients, column: :edim_patient_id, primary_key: :patient_id
    end
  end
end
